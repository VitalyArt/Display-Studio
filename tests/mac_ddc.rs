#![cfg(target_os = "macos")]
use serde_json::Value;
use std::{fs, os::unix::fs::PermissionsExt, process::Command};

#[test]
fn bundled_helper_reads_brightness_and_reports_stdout_errors() {
    let root = std::env::temp_dir().join(format!("DDC test {}.app", std::process::id()));
    let contents = root.join("Contents");
    fs::create_dir_all(contents.join("MacOS")).unwrap();
    fs::create_dir_all(contents.join("Helpers")).unwrap();
    let cli = contents.join("MacOS/DisplayStudio");
    fs::copy(env!("CARGO_BIN_EXE_msi-monitor"), &cli).unwrap();
    let helper = contents.join("Helpers/m1ddc");
    fs::write(
        &helper,
        r#"#!/bin/sh
case "$*" in
  "display list") echo "[1] Test Panel (12345678-1234)" ;;
  "display 1 get luminance")
    if [ "$FAIL_READ" = yes ]; then echo "No DDC service"; exit 1; fi
    echo 80 ;;
  "display 1 max luminance") echo 200 ;;
  *) exit 2 ;;
esac
"#,
    )
    .unwrap();
    fs::set_permissions(&helper, fs::Permissions::from_mode(0o755)).unwrap();
    let run = |args: &[&str], fail: &str| -> Value {
        let out = Command::new(&cli)
            .env("PATH", "/usr/bin:/bin")
            .env("FAIL_READ", fail)
            .args(args)
            .output()
            .unwrap();
        serde_json::from_slice(&out.stdout).unwrap()
    };
    let devices = run(&["list"], "no");
    let panel = devices
        .as_array()
        .unwrap()
        .iter()
        .find(|d| d["model"] == "Test Panel (12345678-1234)")
        .unwrap();
    let args = [
        "--device",
        panel["id"].as_str().unwrap(),
        "status",
        "brightness",
    ];
    assert_eq!(run(&args, "no")["values"]["brightness"], 40);
    assert_eq!(
        run(&args, "yes")["errors"]["brightness"],
        "DDC failed: No DDC service"
    );
    fs::remove_dir_all(root).unwrap();
}
