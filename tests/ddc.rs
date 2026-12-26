#![cfg(target_os = "linux")]
use serde_json::Value;
use std::{fs, os::unix::fs::PermissionsExt, process::Command};

#[test]
fn ddc_discovery_scaling_and_reconnection() {
    let dir = std::env::temp_dir().join(format!("studio-ddc-{}", std::process::id()));
    fs::create_dir_all(&dir).unwrap();
    let tool = dir.join("ddcutil");
    fs::write(
        &tool,
        r#"#!/bin/sh
case "$*" in
  detect*) echo "Display 1"; echo "I2C bus: /dev/i2c-4"; echo "Monitor: DEL:U27:$PANEL";;
  *capabilities*) echo 'vcp(10 60(0f 11))';;
  *'getvcp 10') read n < "$STATE"; echo "VCP 10 C $n 200";;
  *'setvcp 10 '*) echo "$6" > "$STATE";;
  *'getvcp 60') echo 'VCP 60 SNC 0x11';;
  *) exit 1;;
esac
"#,
    )
    .unwrap();
    fs::set_permissions(&tool, fs::Permissions::from_mode(0o700)).unwrap();
    let state = dir.join("state");
    fs::write(&state, "80\n").unwrap();
    let run = |panel: &str, args: &[&str]| {
        Command::new(env!("CARGO_BIN_EXE_msi-monitor"))
            .env("PATH", &dir)
            .env("STATE", &state)
            .env("PANEL", panel)
            .args(args)
            .output()
            .unwrap()
    };
    let list: Value = serde_json::from_slice(&run("A", &["list"]).stdout).unwrap();
    let id = list
        .as_array()
        .unwrap()
        .iter()
        .find(|d| d["model"] == "DEL:U27:A")
        .unwrap()["id"]
        .as_str()
        .unwrap();
    let read = run("A", &["--device", id, "status", "brightness"]);
    assert_eq!(
        serde_json::from_slice::<Value>(&read.stdout).unwrap()["values"]["brightness"],
        40
    );
    assert_eq!(fs::read_to_string(&state).unwrap(), "80\n");
    let args = ["--device", id, "set", "brightness=75"];
    assert!(!run("B", &args).status.success());
    assert_eq!(fs::read_to_string(&state).unwrap(), "80\n");
    assert!(run("A", &args).status.success());
    assert_eq!(fs::read_to_string(&state).unwrap(), "150\n");
    assert!(!run("A", &["--device", id, "set", "input=1"])
        .status
        .success());
    fs::remove_dir_all(dir).unwrap();
}
