// Linux i2c-dev, restricted to external DRM connectors with a validated EDID.
use super::*;
use std::{
    fs::{self, File, OpenOptions},
    io::{Read, Write},
    os::fd::AsRawFd,
    path::Path,
    thread::sleep,
    time::Duration,
};

fn descriptor(edid: &[u8], tag: u8) -> Option<String> {
    edid[54..126]
        .as_chunks::<18>()
        .0
        .iter()
        .find(|d| d[..4] == [0, 0, 0, tag])
        .map(|d| {
            String::from_utf8_lossy(&d[5..18])
                .trim_matches(|c: char| c.is_whitespace() || c == '\0')
                .replace([':', '\n', '\r'], " ")
        })
        .filter(|s| !s.is_empty())
}
fn model(bytes: &[u8]) -> Option<String> {
    let e = bytes.get(..128)?;
    if e[..8] != [0, 255, 255, 255, 255, 255, 255, 0]
        || e.iter().fold(0u8, |s, b| s.wrapping_add(*b)) != 0
    {
        return None;
    }
    let vendor = u16::from_be_bytes([e[8], e[9]]);
    let maker: String = [10, 5, 0]
        .iter()
        .map(|shift| (64 + ((vendor >> shift) & 31) as u8) as char)
        .collect();
    let name = descriptor(e, 0xfc)
        .unwrap_or_else(|| format!("{:04X}", u16::from_le_bytes([e[10], e[11]])));
    let serial = descriptor(e, 0xff)
        .unwrap_or_else(|| u32::from_le_bytes([e[12], e[13], e[14], e[15]]).to_string());
    Some(format!("{maker}:{name}:{serial}"))
}

pub fn scan(root: &Path) -> Vec<Value> {
    let mut devices = Vec::new();
    for entry in fs::read_dir(root).into_iter().flatten().flatten() {
        let path = entry.path();
        let name = entry.file_name();
        let Some((_, port)) = name.to_str().and_then(|n| n.split_once('-')) else {
            continue;
        };
        if !["HDMI-", "DP-", "DVI-", "VGA-", "USB-"]
            .iter()
            .any(|p| port.starts_with(p))
            || !fs::read_to_string(path.join("status")).is_ok_and(|s| s.trim() == "connected")
        {
            continue;
        }
        let Ok(bus) = path.join("ddc").canonicalize() else {
            continue;
        };
        let Some(index) = bus
            .file_name()
            .and_then(|n| n.to_str())
            .and_then(|n| n.strip_prefix("i2c-"))
            .and_then(|s| s.parse::<u16>().ok())
        else {
            continue;
        };
        let Some(label) = fs::read(path.join("edid")).ok().and_then(|b| model(&b)) else {
            continue;
        };
        let mut found = detect(
            &format!("I2C bus: /dev/i2c-{index}\nMonitor: {label}"),
            false,
        );
        for d in &mut found {
            d["native"] = json!(true);
        }
        devices.extend(found);
    }
    devices
}

fn xor(seed: u8, data: &[u8]) -> u8 {
    data.iter().fold(seed, |acc, b| acc ^ b)
}
fn packet(payload: &[u8]) -> Vec<u8> {
    let mut data = vec![0x51, 0x80 | payload.len() as u8];
    data.extend_from_slice(payload);
    data.push(xor(0x6e, &data));
    data
}
fn reply(data: &[u8], opcode: u8) -> Result<&[u8], String> {
    if data.len() < 4 || data[0] != 0x6e || data[1] & 0x80 == 0 || data[2] != opcode {
        return Err("Invalid DDC header".into());
    }
    let end = usize::from(data[1] & 127) + 2;
    if end < 3 || end >= data.len() || xor(0x50, &data[..=end]) != 0 {
        return Err("Invalid DDC length or checksum".into());
    }
    Ok(&data[3..end])
}
fn vcp(data: &[u8], code: u8) -> Result<(u16, u16), String> {
    match reply(data, 2)? {
        [0, key, _, mh, ml, h, l] if *key == code => {
            Ok((u16::from_be_bytes([*h, *l]), u16::from_be_bytes([*mh, *ml])))
        }
        _ => Err("Unsupported or mismatched VCP reply".into()),
    }
}

pub struct Bus(File);
impl Bus {
    pub fn open(index: &str) -> Result<Self, String> {
        let bus = index.parse::<u16>().map_err(err)?;
        let file = OpenOptions::new()
            .read(true)
            .write(true)
            .open(format!("/dev/i2c-{bus}"))
            .map_err(|e| format!("/dev/i2c-{bus}: {e}"))?;
        unsafe extern "C" {
            fn ioctl(fd: i32, request: std::ffi::c_ulong, ...) -> i32;
        }
        // SAFETY: I2C_SLAVE takes a scalar 7-bit address. Never force a busy address.
        if unsafe { ioctl(file.as_raw_fd(), 0x0703, 0x37 as std::ffi::c_ulong) } < 0 {
            return Err(std::io::Error::last_os_error().to_string());
        }
        Ok(Self(file))
    }
    fn send(&self, payload: &[u8]) -> Result<(), String> {
        let bytes = packet(payload);
        if (&self.0).write(&bytes).map_err(err)? != bytes.len() {
            return Err("Short DDC write".into());
        }
        sleep(Duration::from_millis(60));
        Ok(())
    }
    fn query(&self, payload: &[u8], length: usize) -> Result<Vec<u8>, String> {
        self.send(payload)?;
        let mut data = vec![0; length];
        let n = (&self.0).read(&mut data).map_err(err)?;
        data.truncate(n);
        Ok(data)
    }
    pub fn read(&self, code: u8) -> Result<(u16, u16), String> {
        vcp(&self.query(&[1, code], 11)?, code)
    }
    pub fn write(&self, code: u8, value: u16) -> Result<(), String> {
        let [h, l] = value.to_be_bytes();
        self.send(&[3, code, h, l])
    }
    pub fn inputs(&self) -> Result<Vec<u16>, String> {
        let mut text = Vec::new();
        for _ in 0..64 {
            let [h, l] = (text.len() as u16).to_be_bytes();
            let data = self.query(&[0xf3, h, l], 38)?;
            let chunk = reply(&data, 0xe3)?;
            if !chunk.starts_with(&[h, l]) {
                return Err("Invalid capabilities offset".into());
            }
            text.extend_from_slice(&chunk[2..]);
            if chunk.len() == 2
                || text.contains(&0)
                || text.windows(3).any(|s| s == b"60(")
                    && !capabilities(&String::from_utf8_lossy(&text)).is_empty()
            {
                break;
            }
        }
        Ok(capabilities(&String::from_utf8_lossy(&text)))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn frames() {
        assert_eq!(packet(&[1, 16]), [0x51, 0x82, 1, 16, 0xac]);
        let mut data = vec![0x6e, 0x88, 2, 0, 16, 0, 0, 200, 0, 80];
        data.push(xor(0x50, &data));
        assert_eq!(vcp(&data, 16), Ok((80, 200)));
        assert!(vcp(&data, 18).is_err());
        data[9] ^= 1;
        assert!(vcp(&data, 16).is_err());
        assert!(vcp(&data[..8], 16).is_err());
    }
    #[test]
    fn edid() {
        let mut bytes = [0u8; 128];
        bytes[1..7].fill(255);
        bytes[8..10].copy_from_slice(&[0x10, 0xac]);
        bytes[57] = 0xfc;
        bytes[59..63].copy_from_slice(b"U272");
        bytes[127] = bytes.iter().fold(0u8, |s, b| s.wrapping_sub(*b));
        assert_eq!(model(&bytes).as_deref(), Some("DEL:U272:0"));
        let root = std::env::temp_dir().join(format!("ddc-drm-{}", std::process::id()));
        let bus = root.join("i2c-8");
        fs::create_dir_all(&bus).unwrap();
        for name in ["card0-DP-1", "card0-eDP-1", "card0-HDMI-A-2"] {
            let port = root.join(name);
            fs::create_dir_all(&port).unwrap();
            fs::write(port.join("edid"), bytes).unwrap();
            fs::write(
                port.join("status"),
                if name.ends_with('2') {
                    "disconnected"
                } else {
                    "connected"
                },
            )
            .unwrap();
            std::os::unix::fs::symlink(&bus, port.join("ddc")).unwrap();
        }
        let found = scan(&root);
        assert_eq!(found.len(), 1);
        assert_eq!(found[0]["model"], "DEL:U272:0");
        assert_eq!(found[0]["native"], true);
        assert!(found[0]["identity"].is_null());
        fs::remove_dir_all(root).unwrap();
        bytes[10] ^= 1;
        assert_eq!(model(&bytes), None);
    }
}
