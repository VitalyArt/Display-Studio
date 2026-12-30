use super::*;
pub struct Setting {
    pub name: &'static str,
    pub code: &'static str,
    pub max: u8,
    pub labels: &'static [&'static str],
}
macro_rules! feature {
 ($name:literal,$code:literal,$max:literal)=>{Setting{name:$name,code:$code,max:$max,labels:&[]}};
 ($name:literal,$code:literal,[$($label:literal),+])=>{Setting{name:$name,code:$code,max:([$($label),+].len()-1) as u8,labels:&[$($label),+]}}
}
// Order is significant. Routing must follow all picture controls.
pub static SETTINGS: &[Setting] = &[
    feature!("game", "00200", ["User", "FPS", "Racing", "RTS", "RPG"]),
    feature!("hdcr", "00240", ["Off", "On"]),
    feature!("adaptive-sync", "00280", ["Off", "On"]),
    feature!("motion", "00230", ["Off", "On"]),
    feature!("fps", "00250", ["Off", "On"]),
    feature!("timer", "00260", ["Off", "1", "2", "3", "4"]),
    feature!(
        "crosshair",
        "00270",
        [
            "Off",
            "Crosshair 1",
            "Crosshair 2",
            "Crosshair 3",
            "Crosshair 4",
            "Crosshair 5",
            "Crosshair 6"
        ]
    ),
    feature!("crosshair-color", "00271", ["White", "Red", "Auto"]),
    feature!("scope", "002A0", ["Off", "On"]),
    feature!("ai-vision", "002B0", ["Off", "On"]),
    feature!("osd-opacity", "00810", 5),
    feature!("info", "00830", ["Off", "On"]),
    feature!("temperature", "00430", ["Cool", "Normal", "Warm", "Custom"]),
    feature!("response", "00220", ["Normal", "Fast", "Fastest"]),
    feature!(
        "night",
        "002;0",
        ["Off", "Normal", "Strong", "Strongest", "AI"]
    ),
    feature!("eye", "00310", ["Off", "On"]),
    feature!("pip", "00600", ["Off", "PIP", "PBP"]),
    feature!("pbp-layout", "006=0", ["Mode 1", "Mode 2"]),
    feature!(
        "pip-source",
        "00620",
        ["HDMI 1", "HDMI 2", "DisplayPort", "USB-C"]
    ),
    feature!(
        "pbp-source",
        "00610",
        ["HDMI 1", "HDMI 2", "DisplayPort", "USB-C"]
    ),
    feature!("pip-size", "00630", ["Small", "Medium", "Large"]),
    feature!(
        "pip-position",
        "00640",
        ["Top left", "Top right", "Bottom left", "Bottom right"]
    ),
    feature!("red", "00431", 100),
    feature!("green", "00432", 100),
    feature!("blue", "00433", 100),
    feature!("sharpness", "00420", 5),
    feature!("contrast", "00410", 100),
    feature!("brightness", "00400", 100),
    feature!("volume", "00870", 100),
    feature!(
        "input",
        "00500",
        ["HDMI 1", "HDMI 2", "DisplayPort", "USB-C"]
    ),
    feature!("kvm", "008>0", ["Auto", "USB-B", "USB-C"]),
];
impl Setting {
    pub fn route(&self) -> bool {
        matches!(self.name, "input" | "kvm")
    }
    pub fn packet(&self, value: Option<u8>) -> Result<[u8; 64], String> {
        if self.code.is_empty() {
            return Err("no HID mapping".into());
        }
        let body = match value {
            Some(v) if v <= self.max => format!("5b{}{v:03}", self.code),
            Some(_) => return Err("range".into()),
            None => format!("58{}", self.code),
        };
        let mut buf = [0; 64];
        buf[0] = 1;
        buf[1..=body.len()].copy_from_slice(body.as_bytes());
        buf[body.len() + 1] = 13;
        Ok(buf)
    }
    pub fn parse(&self, buf: &[u8]) -> Result<u8, String> {
        let body = response(buf)?;
        let v = body
            .strip_prefix(&format!("5b{}", self.code))
            .filter(|s| s.len() == 3 && s.bytes().all(|b| b.is_ascii_digit()))
            .and_then(|s| s.parse::<u8>().ok())
            // 003 is a combined PBP state on MAG401QR, never a writable mode.
            .map(|v| if self.code == "00600" && v == 3 { 2 } else { v })
            .filter(|v| *v <= self.max);
        v.ok_or_else(|| format!("invalid reply: {}", self.name))
    }
}
pub fn response(buf: &[u8]) -> Result<&str, String> {
    let body = buf.strip_prefix(&[1]).ok_or("report ID")?;
    let n = body
        .iter()
        .position(|b| *b == 13)
        .ok_or("truncated report")?;
    std::str::from_utf8(&body[..n]).map_err(err)
}
