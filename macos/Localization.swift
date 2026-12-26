import Foundation

private let translations: [String: String] = {
  #if PREVIEW_TEST
    let language = ProcessInfo.processInfo.environment["DISPLAY_LANGUAGE"] ?? "en"
    let url = URL(fileURLWithPath: "macos/\(language).lproj/Strings.json")
  #else
    guard let url = Bundle.main.url(forResource: "Strings", withExtension: "json") else {
      return [:]
    }
  #endif
  guard let data = try? Data(contentsOf: url) else { return [:] }
  return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
}()

func L(_ key: String, _ values: String...) -> String {
  let text = translations[key] ?? key
  return values.isEmpty ? text : String(format: text, arguments: values)
}
