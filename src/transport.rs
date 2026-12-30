#[cfg(any(target_os = "linux", test))]
#[path = "linux_ddc.rs"]
mod linux_ddc;
use super::*;
use hidapi::{HidApi, HidDevice};
use std::process::Command;
pub trait Transport {
    fn read(&mut self, s: &Setting) -> Result<u8, String>;
    fn write(&mut self, s: &Setting, v: u8) -> Result<(), String>;
}
#[derive(Default)]
pub struct Demo(pub Map);
impl Transport for Demo {
    fn read(&mut self, s: &Setting) -> Result<u8, String> {
        let initial = match s.name {
            "crosshair" | "crosshair-color" => 0,
            _ => s.max / 2,
        };
        Ok(self.0.get(s.name).copied().unwrap_or(initial))
    }
    fn write(&mut self, s: &Setting, v: u8) -> Result<(), String> {
        self.0.insert(s.name.into(), v);
        Ok(())
    }
}
fn candidates(api: &HidApi) -> impl Iterator<Item = &hidapi::DeviceInfo> {
    // macOS can enumerate multiple usage collections for one HID path.
    let mut paths = std::collections::HashSet::new();
    api.device_list()
        .filter(|d| d.vendor_id() == 0x1462 && d.product_id() == 0x3fa4)
        .filter(move |d| paths.insert(d.path()))
}
fn fingerprint(value: &str) -> String {
    // Stable opaque local identifier, not a security boundary.
    let hash = value.bytes().fold(14695981039346656037u64, |h, b| {
        (h ^ b as u64).wrapping_mul(1099511628211)
    });
    format!("{hash:016x}")
}
fn hid_identity(d: &hidapi::DeviceInfo) -> Option<String> {
    d.serial_number()
        .filter(|s| !s.trim_matches('0').is_empty())
        .map(|s| format!("hid:{}", fingerprint(s)))
}
fn key(d: &hidapi::DeviceInfo) -> String {
    format!(
        "hid:{}:{}",
        fingerprint(&d.path().to_string_lossy()),
        hid_identity(d).unwrap_or_default()
    )
}
fn detect(text: &str, mac: bool) -> Vec<Value> {
    let mut entries = Vec::new();
    let mut bus = None;
    for line in text.lines().map(str::trim) {
        let (index, label) = if mac {
            let Some((index, label)) = line.strip_prefix('[').and_then(|s| s.split_once(']'))
            else {
                continue;
            };
            let Ok(index) = index.parse::<u16>() else {
                continue;
            };
            (index, label.trim())
        } else {
            if line.starts_with("Display ") || line.starts_with("Invalid display") {
                bus = None;
            }
            if let Some((_, n)) = line.split_once("/dev/i2c-") {
                bus = n.trim().parse::<u16>().ok();
            }
            let (Some(index), Some(label)) = (bus, line.strip_prefix("Monitor:")) else {
                continue;
            };
            (index, label.trim())
        };
        if label.is_empty() {
            continue;
        }
        let signature = fingerprint(label);
        let stable = if mac {
            label
                .rsplit_once('(')
                .and_then(|(_, v)| v.strip_suffix(')'))
                .is_some_and(|v| v.len() >= 8 && v.contains('-'))
        } else {
            label
                .split(':')
                .nth(2)
                .is_some_and(|v| !v.trim().trim_matches('0').is_empty())
        };
        let identity = stable.then(|| format!("ddc:{signature}"));
        let title = if mac {
            label.split(" (").next().unwrap_or(label).to_string()
        } else {
            label.split(':').take(2).collect::<Vec<_>>().join(" ")
        };
        entries.push(json!({"id":format!("ddc:{index}:{signature}"),"identity":identity,"label":format!("DDC · {title}"),"model":label}));
    }
    entries
}
fn unique(entries: &mut [Value]) {
    let mut counts = BTreeMap::new();
    for entry in entries.iter() {
        if let Some(id) = entry["identity"].as_str() {
            *counts.entry(id.to_owned()).or_insert(0) += 1;
        }
    }
    for entry in entries {
        if entry["identity"].as_str().is_some_and(|id| counts[id] > 1) {
            entry["identity"] = Value::Null;
            entry["ambiguous"] = json!(true);
        }
    }
}
pub fn list() -> Result<Value, String> {
    let mut devices = Vec::new();
    if let Ok(api) = HidApi::new() {
        devices.extend(candidates(&api).map(|d|json!({"id":key(d),"identity":hid_identity(d),"model":d.product_string(),"label":format!("MSI · USB HID · {}", d.product_string().unwrap_or("1462:3fa4"))})));
    }
    let output = if cfg!(target_os = "macos") {
        Command::new(mac_tool()).args(["display", "list"]).output()
    } else {
        Command::new("ddcutil").args(["detect", "--brief"]).output()
    };
    if let Ok(out) = output {
        devices.extend(detect(
            &String::from_utf8_lossy(&out.stdout),
            cfg!(target_os = "macos"),
        ));
    }
    #[cfg(any(target_os = "linux", test))]
    if cfg!(target_os = "linux")
        && !devices
            .iter()
            .any(|d| d["id"].as_str().is_some_and(|id| id.starts_with("ddc:")))
    {
        devices.extend(linux_ddc::scan(std::path::Path::new("/sys/class/drm")));
    }
    unique(&mut devices);
    Ok(json!(devices))
}
pub struct Hid(HidDevice);
impl Hid {
    pub fn open(id: &str) -> Result<Self, String> {
        let api = HidApi::new().map_err(err)?;
        let mut found = candidates(&api).filter(|d| key(d) == id);
        let d = found.next().ok_or("MSI HID disconnected")?;
        if found.next().is_some() {
            return Err("ambiguous device".into());
        }
        Ok(Self(d.open_device(&api).map_err(err)?))
    }
    fn exchange(&self, s: &Setting, v: Option<u8>) -> Result<Vec<u8>, String> {
        let req = s.packet(v)?;
        if self.0.write(&req).map_err(err)? != 64 {
            return Err("short write".into());
        }
        let mut buf = [0; 64];
        let n = self.0.read_timeout(&mut buf, 450).map_err(err)?;
        if n == 0 {
            return Err("timeout".into());
        }
        Ok(buf[..n].to_vec())
    }
}
impl Transport for Hid {
    fn read(&mut self, s: &Setting) -> Result<u8, String> {
        let read = || s.parse(&self.exchange(s, None)?);
        let mut result = read();
        if matches!(s.name, "pip" | "pbp-layout") {
            // Mode transitions can temporarily suspend HID replies. Never replay writes.
            let deadline = std::time::Instant::now() + std::time::Duration::from_secs(4);
            while let Err(reason) = &result {
                if std::time::Instant::now() >= deadline
                    || (reason != "timeout" && reason != "invalid reply: pbp-layout")
                {
                    break;
                }
                std::thread::sleep(std::time::Duration::from_millis(300));
                result = read();
            }
        }
        result
    }
    fn write(&mut self, s: &Setting, v: u8) -> Result<(), String> {
        let ack = self.exchange(s, Some(v))?;
        if response(&ack)? == "5600+" || s.parse(&ack) == Ok(v) {
            Ok(())
        } else {
            Err("no ACK".into())
        }
    }
}
fn bundled_tool(exe: &std::path::Path) -> Option<std::path::PathBuf> {
    let contents = exe.parent()?.parent()?;
    exe.ends_with("Contents/MacOS/DisplayStudio")
        .then(|| contents.join("Helpers/m1ddc"))
}

fn mac_tool() -> std::path::PathBuf {
    // The app always uses its signed helper, even if PATH contains another copy.
    if let Some(path) = std::env::current_exe()
        .ok()
        .and_then(|exe| bundled_tool(&exe))
    {
        return path;
    }
    // Preserve standalone CLI support.
    ["/opt/homebrew/bin/m1ddc", "/usr/local/bin/m1ddc"]
        .into_iter()
        .find(|p| std::path::Path::new(p).exists())
        .unwrap_or("m1ddc")
        .into()
}
pub struct Ddc {
    id: String,
    selector: String,
    #[cfg(any(target_os = "linux", test))]
    bus: Option<linux_ddc::Bus>,
    inputs: Vec<u16>,
    maxima: BTreeMap<String, u16>,
}
fn parse_linux(raw: &str) -> Result<(u16, u16), String> {
    let parts: Vec<_> = raw.split_whitespace().collect();
    match parts.as_slice() {
        ["VCP", _, "C", v, max, ..] => Ok((v.parse().map_err(err)?, max.parse().map_err(err)?)),
        ["VCP", _, "SNC", v, ..] => Ok((
            u16::from_str_radix(v.trim_start_matches("0x"), 16).map_err(err)?,
            0,
        )),
        _ => Err("invalid or unsupported DDC reply".into()),
    }
}
fn percentage(n: u16, max: u16) -> Result<u8, String> {
    if max == 0 || n > max {
        return Err("invalid DDC range".into());
    }
    Ok(((u32::from(n) * 100 + u32::from(max) / 2) / u32::from(max)) as u8)
}
fn capabilities(raw: &str) -> Vec<u16> {
    raw.split_once("60(")
        .and_then(|(_, s)| s.split_once(')'))
        .map(|(s, _)| {
            s.split_whitespace()
                .filter_map(|n| u16::from_str_radix(n, 16).ok())
                .collect()
        })
        .unwrap_or_default()
}
const INPUTS: [u16; 4] = [17, 18, 15, 27];
impl Ddc {
    fn normalize(&mut self, s: &Setting, n: u16, max: u16) -> Result<u8, String> {
        if s.name == "input" {
            return INPUTS
                .iter()
                .position(|&code| code == n && self.inputs.contains(&code))
                .map(|v| v as u8)
                .ok_or("unknown input".into());
        }
        let pct = percentage(n, max)?;
        self.maxima.insert(s.name.into(), max);
        Ok(pct)
    }

    fn lookup(id: &str) -> Result<Value, String> {
        list()?
            .as_array()
            .unwrap()
            .iter()
            .find(|d| d["id"] == id && d["ambiguous"] != true)
            .cloned()
            .ok_or_else(|| {
                "Display missing or ambiguous. Scan again and check DDC permissions.".into()
            })
    }
    pub fn open(id: &str) -> Result<Self, String> {
        let d = Self::lookup(id)?;
        let selector = id.split(':').nth(1).ok_or("invalid selector")?.to_owned();
        let model = d["model"]
            .as_str()
            .unwrap_or_default()
            .replace(' ', "")
            .to_uppercase();
        #[cfg(any(target_os = "linux", test))]
        let bus = if d["native"] == true {
            Some(linux_ddc::Bus::open(&selector)?)
        } else {
            None
        };
        let inputs = if model.contains("MAG401QR") {
            INPUTS.to_vec()
        } else if cfg!(target_os = "linux") && d["native"] != true {
            Command::new("ddcutil")
                .args(["--bus", &selector, "capabilities", "--terse"])
                .output()
                .ok()
                .filter(|o| o.status.success())
                .map(|o| capabilities(&String::from_utf8_lossy(&o.stdout)))
                .unwrap_or_default()
        } else {
            vec![]
        };
        Ok(Self {
            id: id.to_owned(),
            selector,
            #[cfg(any(target_os = "linux", test))]
            bus,
            inputs,
            maxima: BTreeMap::new(),
        })
    }
    fn control(key: &str) -> Result<(&'static str, &'static str), String> {
        Ok(match key {
            "brightness" => ("luminance", "10"),
            "contrast" => ("contrast", "12"),
            "red" => ("red", "16"),
            "green" => ("green", "18"),
            "blue" => ("blue", "1A"),
            "volume" => ("volume", "62"),
            "input" => ("input", "60"),
            _ => return Err("HID only".into()),
        })
    }
    fn command(&self, key: &str, action: &str, value: Option<u16>) -> Result<String, String> {
        let (name, code) = Self::control(key)?;
        let mut cmd = if cfg!(target_os = "macos") {
            let mut c = Command::new(mac_tool());
            c.args(["display", &self.selector, action, name]);
            c
        } else {
            let mut c = Command::new("ddcutil");
            c.args([
                "--bus",
                &self.selector,
                "--terse",
                if value.is_some() { "setvcp" } else { "getvcp" },
                code,
            ]);
            c
        };
        if let Some(v) = value {
            cmd.arg(v.to_string());
        }
        let out = cmd.output().map_err(err)?;
        if !out.status.success() {
            // m1ddc reports some failures on stdout, ddcutil typically uses stderr.
            let stderr = String::from_utf8_lossy(&out.stderr);
            let stdout = String::from_utf8_lossy(&out.stdout);
            let detail = [stderr.trim(), stdout.trim()]
                .into_iter()
                .find(|s| !s.is_empty())
                .map(str::to_owned)
                .unwrap_or_else(|| out.status.to_string());
            return Err(format!("DDC failed: {detail}"));
        }
        Ok(String::from_utf8_lossy(&out.stdout).trim().into())
    }
}
impl Transport for Ddc {
    fn read(&mut self, s: &Setting) -> Result<u8, String> {
        let input = s.name == "input";
        #[cfg(any(target_os = "linux", test))]
        if let Some(bus) = &self.bus {
            if input && self.inputs.is_empty() {
                self.inputs = bus.inputs()?;
            }
            if !input || !self.inputs.is_empty() {
                let code = u8::from_str_radix(Self::control(s.name)?.1, 16).map_err(err)?;
                let (n, max) = bus.read(code)?;
                return self.normalize(s, n, max);
            }
        }
        if input && self.inputs.is_empty() {
            return Err("Input list unavailable".into());
        }
        let raw = self.command(s.name, "get", None)?;
        let (n, max) = if cfg!(target_os = "macos") {
            (
                raw.parse::<u16>().map_err(err)?,
                if input {
                    0
                } else {
                    self.command(s.name, "max", None)?.parse().map_err(err)?
                },
            )
        } else {
            parse_linux(&raw)?
        };
        self.normalize(s, n, max)
    }
    fn write(&mut self, s: &Setting, v: u8) -> Result<(), String> {
        let raw = if s.name == "input" {
            *INPUTS
                .get(v as usize)
                .filter(|code| self.inputs.contains(code))
                .ok_or("unsupported input")?
        } else {
            let max = self.maxima.get(s.name).ok_or("read range first")?;
            ((u32::from(v) * u32::from(*max) + 50) / 100) as u16
        };
        Self::lookup(&self.id)?;
        #[cfg(any(target_os = "linux", test))]
        if let Some(bus) = &self.bus {
            let code = u8::from_str_radix(Self::control(s.name)?.1, 16).map_err(err)?;
            return bus.write(code, raw);
        }
        self.command(s.name, "set", Some(raw)).map(|_| ())
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn helper_location() {
        use std::path::Path;
        let app = Path::new("/Volumes/External Disk/Display Studio.app/Contents");
        assert_eq!(
            bundled_tool(&app.join("MacOS/DisplayStudio")),
            Some(app.join("Helpers/m1ddc"))
        );
        assert_eq!(
            bundled_tool(Path::new("/usr/local/bin/display-studio")),
            None
        );
    }
    #[test]
    fn discovery() {
        let devices = detect(
            "Display 1\n I2C bus: /dev/i2c-3\n Monitor: DEL:U27:ABC\nDisplay 2\n Monitor: OTHER",
            false,
        );
        assert_eq!(devices.len(), 1);
        let mut mac = detect("[1] Dell (12345678-1234)\n[2] Dell (12345678-1234)", true);
        unique(&mut mac);
        assert!(mac[0]["identity"].is_null() && mac[1]["ambiguous"] == true);
        assert_ne!(mac[0]["id"], mac[1]["id"]);
    }
    #[test]
    fn ranges() {
        assert_eq!(parse_linux("VCP 10 C 100 200"), Ok((100, 200)));
        assert_eq!(percentage(100, 200), Ok(50));
        assert!(percentage(1, 0).is_err());
        assert!(parse_linux("VCP 10 ERR").is_err());
        assert_eq!(capabilities("vcp(10 60(0f 11))"), vec![15, 17]);
    }
}
