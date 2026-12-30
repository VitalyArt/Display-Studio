mod protocol;
mod transport;
use protocol::*;
use serde_json::{json, Value};
use std::{
    collections::BTreeMap,
    ffi::{c_char, CStr, CString},
    sync::Mutex,
};
use transport::*;
type Map = BTreeMap<String, u8>;
fn err(e: impl std::fmt::Display) -> String {
    e.to_string()
}
static DEMO: Mutex<Option<Demo>> = Mutex::new(None);
static IO: Mutex<()> = Mutex::new(());
pub fn validate(values: &Map) -> Result<(), String> {
    if values.is_empty() {
        return Err("empty profile".into());
    }
    for (k, v) in values {
        let s = SETTINGS
            .iter()
            .find(|s| s.name == k)
            .ok_or_else(|| format!("unknown: {k}"))?;
        if *v > s.max {
            return Err(format!("{k}: 0..{}", s.max));
        }
    }
    Ok(())
}
fn execute(t: &mut dyn Transport, q: &Value) -> Result<Value, String> {
    let mut values = Map::new();
    let mut errors = BTreeMap::new();
    let mut skipped = Vec::new();
    let mut uncertain = BTreeMap::new();
    match q["op"].as_str() {
        Some("read") => {
            for s in SETTINGS {
                if q["device"].as_str().is_some_and(|v| v.starts_with("ddc:"))
                    && q["op"] == "read"
                    && !matches!(
                        s.name,
                        "input" | "brightness" | "volume" | "contrast" | "red" | "green" | "blue"
                    )
                {
                    continue;
                }
                if let Some(k) = q["key"].as_str() {
                    if k != s.name {
                        continue;
                    }
                }
                // V51 returns a truncated layout while PBP is off.
                if s.name == "pbp-layout"
                    && q["device"] != "demo"
                    && q["key"].as_str().is_none()
                    && values.get("pip") != Some(&2)
                {
                    continue;
                }
                match t.read(s) {
                    Ok(v) => {
                        values.insert(s.name.into(), v);
                    }
                    Err(e) => {
                        errors.insert(s.name, e);
                    }
                }
            }
            if errors.is_empty() && values.is_empty() {
                return Err("unknown setting".into());
            }
        }
        Some("apply") => {
            let requested: Map = serde_json::from_value(q["values"].clone()).map_err(err)?;
            validate(&requested)?;
            for s in SETTINGS {
                if s.name == "pbp-layout" {
                    if !requested.contains_key(s.name) {
                        if values.get("pip") == Some(&2) {
                            if let Ok(layout) = t.read(s) {
                                values.insert(s.name.into(), layout);
                            }
                        }
                        continue;
                    }
                    let active = if requested.contains_key("pip") {
                        values.get("pip") == Some(&2)
                    } else {
                        t.read(SETTINGS.iter().find(|x| x.name == "pip").unwrap()) == Ok(2)
                    };
                    if !active {
                        errors.insert(s.name, "PBP must be active".into());
                        continue;
                    }
                }
                let Some(&v) = requested.get(s.name) else {
                    continue;
                };
                // Avoid silently changing additional controls to enable MPRT.
                if s.name == "motion"
                    && v == 1
                    && (requested.contains_key("brightness")
                        || requested.contains_key("response")
                        || ["hdcr", "adaptive-sync", "pip", "ai-vision"]
                            .iter()
                            .any(|k| requested.get(*k).is_some_and(|x| *x != 0)))
                {
                    errors.insert(s.name, "MPRT conflicts with selected controls".into());
                    continue;
                }
                if s.route() && (q["route"] != true || !errors.is_empty() || !uncertain.is_empty())
                {
                    skipped.push(s.name);
                    continue;
                }
                match t.read(s) {
                    Err(e) => {
                        errors.insert(s.name, e);
                        continue;
                    }
                    Ok(old) if v == old => {
                        values.insert(s.name.into(), v);
                        continue;
                    }
                    _ => {}
                }
                if let Err(e) = t.write(s, v) {
                    uncertain.insert(s.name, e);
                    continue;
                }
                match t.read(s) {
                    Ok(actual) => {
                        values.insert(s.name.into(), actual);
                        if actual != v {
                            errors.insert(s.name, format!("expected {v}, got {actual}"));
                        }
                    }
                    Err(e) => {
                        uncertain.insert(s.name, e);
                    }
                }
            }
        }
        _ => return Err("unknown operation".into()),
    }
    Ok(json!({"values":values,"errors":errors,"skipped":skipped,"unconfirmed":uncertain}))
}
pub fn request(q: Value) -> Result<Value, String> {
    let _guard = IO.lock().map_err(err)?;
    match q["op"].as_str() {
        Some("list") => return list(),
        Some("schema") => {
            return Ok(Value::Array(
                SETTINGS
                    .iter()
                    .map(|s| json!({"id":s.name,"max":s.max,"labels":s.labels,"code":s.code}))
                    .collect(),
            ))
        }
        _ => {}
    }
    let id = q["device"].as_str().ok_or("select --device ID or --demo")?;
    match id {
        "demo" => execute(
            DEMO.lock().map_err(err)?.get_or_insert_with(Demo::default),
            &q,
        ),
        x if x.starts_with("hid:") => execute(&mut Hid::open(x)?, &q),
        x if x.starts_with("ddc:") => execute(&mut Ddc::open(x)?, &q),
        _ => Err("unknown device".into()),
    }
}
/// # Safety
/// Pass a live, NUL-terminated UTF-8 string. Free the result once with msi_free.
#[no_mangle]
pub unsafe extern "C" fn msi_request(ptr: *const c_char) -> *mut c_char {
    let r = std::panic::catch_unwind(|| {
        if ptr.is_null() {
            return Err("null request".into());
        }
        request(serde_json::from_slice(CStr::from_ptr(ptr).to_bytes()).map_err(err)?)
    })
    .unwrap_or_else(|_| Err("core failure".into()))
    .unwrap_or_else(|e| json!({"error":e}));
    CString::new(r.to_string()).unwrap().into_raw()
}
/// # Safety
/// Only pass an outstanding pointer from msi_request.
#[no_mangle]
pub unsafe extern "C" fn msi_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        drop(CString::from_raw(ptr))
    }
}
#[cfg(test)]
mod tests;
