import CryptoKit
import Foundation

let plist = try Data(contentsOf: URL(fileURLWithPath: "macos/Info.plist"))
let info = try PropertyListDecoder().decode(PublicKeyInfo.self, from: plist)
struct PublicKeyInfo: Decodable { let SUPublicEDKey: String }
guard CommandLine.arguments.count == 3,
      let raw = Data(base64Encoded: info.SUPublicEDKey),
      let signature = Data(base64Encoded: CommandLine.arguments[2]) else {
    fatalError("Missing or invalid Sparkle verification inputs")
}
let key = try Curve25519.Signing.PublicKey(rawRepresentation: raw)
let dmg = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]), options: .mappedIfSafe)
if !key.isValidSignature(signature, for: dmg) {
    print("DMG signature does not match SUPublicEDKey")
    exit(1)
}
