use super::*;
#[test]
fn frames() {
    let s = SETTINGS.iter().find(|s| s.name == "brightness").unwrap();
    assert_eq!(&s.packet(None).unwrap()[..9], b"\x015800400\r");
    assert_eq!(&s.packet(Some(43)).unwrap()[..12], b"\x015b00400043\r");
    for x in SETTINGS {
        for n in 0..=x.max {
            assert_eq!(x.parse(&x.packet(Some(n)).unwrap()), Ok(n));
        }
    }
    for b in [
        b"\x015b00400101\r".as_slice(),
        b"\x015b00410010\r",
        b"\x015b00400022",
        b"",
        b"\x005b00400000\r",
    ] {
        assert!(s.parse(b).is_err())
    }
}
#[derive(Default)]
struct Fake {
    demo: Demo,
    writes: Vec<String>,
    fail: Option<&'static str>,
}
impl Transport for Fake {
    fn read(&mut self, s: &Setting) -> Result<u8, String> {
        if self.fail == Some("disconnect") && !self.writes.is_empty() {
            return Err("disconnect".into());
        }
        if self.fail == Some(s.name) {
            return Err("timeout".into());
        }
        self.demo.read(s)
    }
    fn write(&mut self, s: &Setting, v: u8) -> Result<(), String> {
        self.writes.push(s.name.into());
        self.demo.write(s, v)
    }
}
fn profile(route: bool) -> Value {
    json!({"op":"apply","route":route,"values":{"contrast":20,"brightness":32,"input":3,"kvm":2}})
}
#[test]
fn error_skips_both_routes() {
    let mut t = Fake {
        fail: Some("contrast"),
        ..Default::default()
    };
    let r = execute(&mut t, &profile(true)).unwrap();
    assert_eq!(t.writes, ["brightness"]);
    assert_eq!(r["skipped"], json!(["input", "kvm"]));
    assert_eq!(r["errors"]["contrast"], "timeout");
}
#[test]
fn routing_requires_permission() {
    for permit in [false, true] {
        let mut t = Fake::default();
        execute(&mut t, &profile(permit)).unwrap();
        assert_eq!(
            t.writes,
            if permit {
                vec!["contrast", "brightness", "input", "kvm"]
            } else {
                vec!["contrast", "brightness"]
            }
        )
    }
}
#[test]
fn interrupted_write_not_retried() {
    let mut t = Fake {
        fail: Some("disconnect"),
        ..Default::default()
    };
    let r = execute(&mut t, &profile(true)).unwrap();
    assert_eq!(t.writes, ["contrast"]);
    assert_eq!(r["unconfirmed"]["contrast"], "disconnect");
}
#[test]
fn invalid_profile_is_atomic() {
    let mut t = Fake::default();
    for k in ["brightness", "unknown"] {
        let mut p = profile(true);
        p["values"][k] = json!(101);
        assert!(execute(&mut t, &p).is_err());
    }
    assert!(t.writes.is_empty());
}
#[test]
fn ffi_invalid_request() {
    unsafe {
        let v = msi_request(c"bad".as_ptr());
        assert!(CStr::from_ptr(v).to_str().unwrap().contains("error"));
        msi_free(v)
    }
}
#[test]
fn mprt_conflict_preserves_other_controls() {
    let mut t = Fake::default();
    let mut q = profile(true);
    q["values"]["motion"] = json!(1);
    let r = execute(&mut t, &q).unwrap();
    assert!(r["errors"]["motion"].is_string());
    assert_eq!(t.writes, ["contrast", "brightness"]);
}
#[test]
fn crosshair_is_independent_of_optix_scope() {
    let mut t = Fake::default();
    let q = json!({"op":"apply","values":{"crosshair":6,"crosshair-color":2}});
    let r = execute(&mut t, &q).unwrap();
    assert_eq!(r["values"], q["values"]);
    assert_eq!(t.writes, ["crosshair", "crosshair-color"]);
    let off = json!({"op":"apply","values":{"crosshair":0}});
    assert_eq!(execute(&mut t, &off).unwrap()["values"]["crosshair"], 0);
    assert_eq!(t.demo.0["crosshair-color"], 2);
    assert!(!t.demo.0.contains_key("scope"));
    for (name, code, max) in [("crosshair", "00270", 6), ("crosshair-color", "00271", 2)] {
        let setting = SETTINGS.iter().find(|s| s.name == name).unwrap();
        assert_eq!(setting.code, code);
        assert!(setting.packet(Some(max + 1)).is_err());
    }
}

#[test]
fn ddc_probe_reports_only_readable_standard_controls() {
    let mut panel = Fake {
        fail: Some("volume"),
        ..Default::default()
    };
    let result = execute(&mut panel, &json!({"op":"read","device":"ddc:test"})).unwrap();
    let values = result["values"].as_object().unwrap();
    assert_eq!(values.len(), 6);
    for key in ["brightness", "contrast", "input", "red", "green", "blue"] {
        assert!(values.contains_key(key));
    }
    assert_eq!(result["errors"]["volume"], "timeout");
    assert!(panel.writes.is_empty());
}

#[test]
fn pbp_combined_state_is_read_only() {
    let pip = SETTINGS.iter().find(|s| s.name == "pip").unwrap();
    assert_eq!(pip.parse(b"\x015b00600003\r"), Ok(2));
    assert!(pip.parse(b"\x015b00600004\r").is_err());
    assert!(pip.packet(Some(3)).is_err());
    let layout = SETTINGS.iter().find(|s| s.name == "pbp-layout").unwrap();
    assert_eq!(&layout.packet(Some(1)).unwrap()[..12], b"\x015b006=0001\r");
    assert!(layout.parse(b"\x015b006=000\0\r").is_err());
    assert!(layout.parse(b"\x015b006=0003\r").is_err());
}

#[test]
fn pbp_layout_follows_confirmed_mode() {
    let mut t = Fake::default();
    let apply =
        |t: &mut Fake, values: Value| execute(t, &json!({"op":"apply","values":values})).unwrap();
    assert!(apply(&mut t, json!({"pbp-layout":1}))["errors"]["pbp-layout"].is_string());
    assert!(t.writes.is_empty());
    let r = apply(&mut t, json!({"pip":2,"pbp-layout":1}));
    assert_eq!(t.writes, ["pip", "pbp-layout"]);
    assert_eq!(r["values"]["pbp-layout"], 1);
    assert_eq!(apply(&mut t, json!({"pip":2}))["values"]["pbp-layout"], 1);
    apply(&mut t, json!({"pip":0}));
    let r = execute(&mut t, &json!({"op":"read"})).unwrap();
    assert!(r["values"].get("pbp-layout").is_none());
}
