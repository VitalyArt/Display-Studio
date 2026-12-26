use msi_monitor::{request, validate};
use serde_json::{json, Value};
use std::{collections::BTreeMap, env, fs, path::PathBuf};
type Map = BTreeMap<String, u8>;
fn run() -> Result<bool, Box<dyn std::error::Error>> {
    let mut args = env::args().skip(1).peekable();
    let device = match args.peek().map(String::as_str) {
        Some("--demo") => args.next().map(|_| "demo".to_owned()),
        Some("--device") => {
            args.next();
            Some(args.next().ok_or("missing device")?)
        }
        _ => None,
    };
    let mut q = json!({"device":device,"route":true});
    let cmd = args.next().unwrap_or_default();
    let pairs = |args: Vec<String>| -> Result<Map, String> {
        args.into_iter()
            .map(|a| {
                let (k, v) = a.split_once('=').ok_or("expected key=value")?;
                Ok((
                    k.to_owned(),
                    v.parse::<u8>().map_err(|_| "expected number")?,
                ))
            })
            .collect()
    };
    match cmd.as_str() {
        "--version" | "-V" => {
            println!(
                "Display Studio {}",
                option_env!("DISPLAY_VERSION").unwrap_or("0.1.0+dev")
            );
            return Ok(true);
        }
        "list" | "schema" => q["op"] = json!(cmd),
        "status" => {
            q["op"] = json!("read");
            q["key"] = json!(args.next())
        }
        "set" => {
            q["op"] = json!("apply");
            q["values"] = json!(pairs(args.collect())?)
        }
        "profile" => {
            let dir = env::var_os("XDG_CONFIG_HOME")
                .map(PathBuf::from)
                .unwrap_or(PathBuf::from(env::var_os("HOME").ok_or("HOME")?).join(".config"))
                .join("msi-monitor");
            let file = dir.join("profiles-v2.json");
            let legacy = dir.join("profiles.json");
            type Profiles = BTreeMap<String, Map>;
            let mut all: BTreeMap<String, Profiles> = if file.exists() {
                serde_json::from_slice(&fs::read(&file)?)?
            } else if legacy.exists() {
                BTreeMap::from([(
                    "unassigned".into(),
                    serde_json::from_slice(&fs::read(legacy)?)?,
                )])
            } else {
                BTreeMap::new()
            };
            let op = args.next().ok_or("list/save/apply/delete/assign")?;
            let owner = match device.as_deref() {
                None if op == "list" => "unassigned".into(),
                Some("demo") => "demo".into(),
                Some(id) => request(json!({"op":"list"}))?
                    .as_array()
                    .unwrap()
                    .iter()
                    .find(|d| d["id"] == id)
                    .and_then(|d| d["identity"].as_str())
                    .ok_or("No unique identity for this display")?
                    .to_owned(),
                None => return Err("select --demo or --device ID first".into()),
            };
            let migrated = if op == "assign" {
                let name = args.peek().ok_or("missing name")?;
                Some(
                    all.entry("unassigned".into())
                        .or_default()
                        .remove(name)
                        .ok_or("unknown legacy profile")?,
                )
            } else {
                None
            };
            let db = all.entry(owner).or_default();
            if op == "list" {
                println!("{}", serde_json::to_string_pretty(&db)?);
                return Ok(true);
            }
            let name = args.next().ok_or("missing profile name")?;
            match op.as_str() {
                "apply" => {
                    q["op"] = json!("apply");
                    q["values"] = json!(db.get(&name).ok_or("unknown profile")?)
                }
                "save" | "delete" | "assign" => {
                    if let Some(values) = migrated {
                        validate(&values)?;
                        if db.contains_key(&name) {
                            return Err("name already exists".into());
                        }
                        db.insert(name, values);
                    } else if op == "save" {
                        let values = pairs(args.collect())?;
                        validate(&values)?;
                        db.insert(name, values);
                    } else {
                        db.remove(&name).ok_or("unknown profile")?;
                    }
                    fs::create_dir_all(&dir)?;
                    let tmp = dir.join(format!(".profiles-{}", std::process::id()));
                    fs::write(&tmp, serde_json::to_vec_pretty(&all)?)?;
                    fs::rename(tmp, file)?;
                    return Ok(true);
                }
                _ => return Err("unknown profile action".into()),
            }
        }
        _ => {
            println!("display-studio [--demo | --device ID] list | schema | status [key] | set key=value ... | profile list/save/apply/delete/assign [NAME] [key=value ...]");
            return Ok(cmd.is_empty() || cmd == "--help");
        }
    }
    let r: Value = request(q)?;
    println!("{}", serde_json::to_string_pretty(&r)?);
    Ok(["errors", "unconfirmed"]
        .iter()
        .all(|k| r[*k].as_object().is_none_or(|m| m.is_empty())))
}
fn main() {
    match run() {
        Ok(true) => {}
        Ok(false) => std::process::exit(2),
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(1)
        }
    }
}
