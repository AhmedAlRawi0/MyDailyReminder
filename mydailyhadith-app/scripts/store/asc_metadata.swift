// Uploads the App Store listing text from fastlane/metadata/<locale>/ through the App Store Connect API.
//     swift scripts/store/asc_metadata.swift            # plan: shows what would change
//     swift scripts/store/asc_metadata.swift --apply    # writes it
// Run from mydailyhadith-app/. Credentials come from the repository root .env (never printed).
// Sets per locale (en-US, fr-FR, ar-SA): name and subtitle (App Information) and description,
// keywords and promotional text (the editable iOS version); and the categories (Reference, Education).
// URLs are left alone until the privacy and support pages exist (docs/STORE-SETUP.md).
import CryptoKit
import Foundation

let apply = CommandLine.arguments.contains("--apply")
let bundleID = "com.buildnest.mydailyhadith"
let locales = ["en-US", "fr-FR", "ar-SA"]
let app = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let repo = app.deletingLastPathComponent()

func fail(_ m: String) -> Never { FileHandle.standardError.write(Data("asc_metadata: \(m)\n".utf8)); exit(1) }

var env: [String: String] = [:]
for line in (try? String(contentsOf: repo.appendingPathComponent(".env"), encoding: .utf8))?.split(separator: "\n") ?? [] where !line.hasPrefix("#") {
    let p = line.split(separator: "=", maxSplits: 1).map(String.init)
    if p.count == 2 { env[p[0]] = p[1] }
}
guard let keyID = env["ASC_KEY_ID"], let issuer = env["ASC_ISSUER_ID"], let keyPath = env["ASC_KEY_PATH"],
      let pem = try? String(contentsOf: repo.appendingPathComponent(keyPath), encoding: .utf8),
      let key = try? P256.Signing.PrivateKey(pemRepresentation: pem) else { fail("App Store Connect key not found in .env") }

func b64(_ d: Data) -> String {
    d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
}
func token() -> String {
    let now = Int(Date().timeIntervalSince1970)
    let h = try! JSONSerialization.data(withJSONObject: ["alg": "ES256", "kid": keyID, "typ": "JWT"])
    let c = try! JSONSerialization.data(withJSONObject: ["iss": issuer, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"])
    let input = b64(h) + "." + b64(c)
    return input + "." + b64(try! key.signature(for: Data(input.utf8)).rawRepresentation)
}

typealias JSON = [String: Any]
func call(_ method: String, _ path: String, _ body: JSON? = nil) -> (Int, JSON) {
    var req = URLRequest(url: URL(string: "https://api.appstoreconnect.apple.com" + path)!)
    req.httpMethod = method
    req.setValue("Bearer " + token(), forHTTPHeaderField: "Authorization")
    if let body {
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try! JSONSerialization.data(withJSONObject: body)
    }
    let sem = DispatchSemaphore(value: 0)
    nonisolated(unsafe) var result: (Int, JSON) = (0, [:])
    URLSession.shared.dataTask(with: req) { data, resp, _ in
        let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? JSON } ?? [:]
        result = ((resp as? HTTPURLResponse)?.statusCode ?? 0, json)
        sem.signal()
    }.resume()
    sem.wait()
    return result
}
func errors(_ j: JSON) -> String {
    ((j["errors"] as? [JSON]) ?? []).map { "\($0["title"] ?? ""): \($0["detail"] ?? "")" }.joined(separator: "; ")
}
func items(_ j: JSON) -> [JSON] { j["data"] as? [JSON] ?? [] }
func attrs(_ j: JSON) -> JSON { j["attributes"] as? JSON ?? [:] }

enum MyDailyHadithText {
    /// A field from fastlane/metadata/<folder>/<field>.txt, without the trailing newline.
    static func read(_ folder: String, _ field: String) -> String {
        let url = app.appendingPathComponent("fastlane/metadata/\(folder)/\(field).txt")
        guard let s = try? String(contentsOf: url, encoding: .utf8) else { fail("missing \(url.path)") }
        return s.trimmingCharacters(in: .newlines)
    }
}

/// PATCH a resource's changed attributes, or POST a new one; prints one line either way.
func upsert(_ type: String, existing: JSON?, wanted: JSON, create: JSON, label: String) {
    if let existing, let id = existing["id"] as? String {
        let current = attrs(existing)
        let changed = wanted.filter { (current[$0.key] as? String) != ($0.value as? String) }
        guard !changed.isEmpty else { print("  \(label): up to date"); return }
        print("  \(label): update \(changed.keys.sorted().joined(separator: ", "))")
        guard apply else { return }
        let (s, j) = call("PATCH", "/v1/\(type)/\(id)", ["data": ["type": type, "id": id, "attributes": changed]])
        print(s == 200 ? "    done" : "    failed \(s): \(errors(j))")
    } else {
        print("  \(label): create")
        guard apply else { return }
        let (s, j) = call("POST", "/v1/\(type)", ["data": create])
        print(s == 201 ? "    done" : "    failed \(s): \(errors(j))")
    }
}

// The app, its editable App Information and its editable iOS version.
let (sa, appJSON) = call("GET", "/v1/apps?filter[bundleId]=\(bundleID)")
guard sa == 200, let appID = items(appJSON).first?["id"] as? String else { fail("app \(bundleID) not found (\(sa)) \(errors(appJSON))") }
let infos = items(call("GET", "/v1/apps/\(appID)/appInfos").1)
let editableInfo = infos.first { !["READY_FOR_DISTRIBUTION", "READY_FOR_SALE"].contains((attrs($0)["state"] ?? attrs($0)["appStoreState"]) as? String ?? "") } ?? infos.first
guard let infoID = editableInfo?["id"] as? String else { fail("no App Information record") }
let versions = items(call("GET", "/v1/apps/\(appID)/appStoreVersions?filter[platform]=IOS").1)
let editableVersion = versions.first { ["PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"]
    .contains((attrs($0)["appVersionState"] ?? attrs($0)["appStoreState"]) as? String ?? "") }
print(apply ? "Applying to App Store Connect" : "Plan (run with --apply to write)")
print("app \(appID); version \(editableVersion.map { attrs($0)["versionString"] as? String ?? "?" } ?? "none editable")")

// Categories.
print("categories: Reference, Education")
if apply {
    let (s, j) = call("PATCH", "/v1/appInfos/\(infoID)", ["data": ["type": "appInfos", "id": infoID, "relationships": [
        "primaryCategory": ["data": ["type": "appCategories", "id": "REFERENCE"]],
        "secondaryCategory": ["data": ["type": "appCategories", "id": "EDUCATION"]]]]])
    print(s == 200 ? "  done" : "  failed \(s): \(errors(j))")
}

let infoLocs = items(call("GET", "/v1/appInfos/\(infoID)/appInfoLocalizations").1)
let versionLocs = editableVersion.flatMap { $0["id"] as? String }.map { items(call("GET", "/v1/appStoreVersions/\($0)/appStoreVersionLocalizations").1) } ?? []

// The English text goes on the app's existing English localization (the primary language may be
// English (Canada), en-CA), so the listing never gets two English versions.
let existingEnglish = (infoLocs + versionLocs).compactMap { attrs($0)["locale"] as? String }.first { $0.hasPrefix("en") }
func storeLocale(_ folder: String) -> String { folder == "en-US" ? (existingEnglish ?? "en-US") : folder }

for folder in locales {
    let locale = storeLocale(folder)
    print(folder == locale ? locale : "\(locale) (text from \(folder))")
    func text(_ l: String, _ f: String) -> String { MyDailyHadithText.read(folder, f) }
    let info: JSON = ["name": text(locale, "name"), "subtitle": text(locale, "subtitle")]
    upsert("appInfoLocalizations", existing: infoLocs.first { attrs($0)["locale"] as? String == locale }, wanted: info,
           create: ["type": "appInfoLocalizations", "attributes": info.merging(["locale": locale]) { a, _ in a },
                    "relationships": ["appInfo": ["data": ["type": "appInfos", "id": infoID]]]],
           label: "name and subtitle")
    guard let version = editableVersion, let versionID = version["id"] as? String else { print("  version text: no editable version"); continue }
    let page: JSON = ["description": text(locale, "description"), "keywords": text(locale, "keywords"),
                      "promotionalText": text(locale, "promotional_text")]
    // Re-read: creating a language's App Information also creates its (empty) version entry.
    let freshVersionLocs = items(call("GET", "/v1/appStoreVersions/\(versionID)/appStoreVersionLocalizations").1)
    upsert("appStoreVersionLocalizations", existing: freshVersionLocs.first { attrs($0)["locale"] as? String == locale }, wanted: page,
           create: ["type": "appStoreVersionLocalizations", "attributes": page.merging(["locale": locale]) { a, _ in a },
                    "relationships": ["appStoreVersion": ["data": ["type": "appStoreVersions", "id": versionID]]]],
           label: "description, keywords, promotional text")
}
