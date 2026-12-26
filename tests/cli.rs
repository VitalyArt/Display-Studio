use std::{fs, process::Command};

#[test]
fn legacy_profile_requires_explicit_assignment() {
    let dir = std::env::temp_dir().join(format!("studio-test-{}", std::process::id()));
    let data = dir.join("msi-monitor");
    fs::create_dir_all(&data).unwrap();
    let old = data.join("profiles.json");
    let json = r#"{"Desk":{"brightness":42}}"#;
    fs::write(&old, json).unwrap();
    let run = |args: &[&str]| {
        Command::new(env!("CARGO_BIN_EXE_msi-monitor"))
            .env("XDG_CONFIG_HOME", &dir)
            .args(args)
            .output()
            .unwrap()
    };
    let apply = ["--demo", "profile", "apply", "Desk"];
    let assign = ["--demo", "profile", "assign", "Desk"];
    assert!(!run(&apply).status.success());
    assert!(run(&assign).status.success());
    assert!(!run(&assign).status.success());
    let out = run(&apply);
    assert!(out.status.success());
    let result: serde_json::Value = serde_json::from_slice(&out.stdout).unwrap();
    assert_eq!(result["values"]["brightness"], 42);
    assert_eq!(fs::read_to_string(old).unwrap(), json);
    fs::remove_dir_all(dir).unwrap();
}
