import CryptoKit
import Foundation

func reject(_ message: String) -> Never {
    FileHandle.standardError.write(Data("Update validation failed: \(message)\n".utf8))
    exit(1)
}

guard CommandLine.arguments.count == 3 else {
    reject("expected a built Info.plist and a folder containing appcast.xml and There.zip")
}
let infoURL = URL(fileURLWithPath: CommandLine.arguments[1])
let folder = URL(fileURLWithPath: CommandLine.arguments[2])
let infoData = try Data(contentsOf: infoURL)
guard let info = try PropertyListSerialization.propertyList(from: infoData, format: nil) as? [String: Any],
      let version = info["CFBundleShortVersionString"] as? String,
      let build = info["CFBundleVersion"] as? String,
      let publicKey = info["SUPublicEDKey"] as? String,
      let keyData = Data(base64Encoded: publicKey),
      info["SUFeedURL"] as? String == "https://github.com/dena-sohrabi/There/releases/latest/download/appcast.xml",
      info["SURequireSignedFeed"] as? Bool == true,
      info["SUVerifyUpdateBeforeExtraction"] as? Bool == true,
      info["SUEnableInstallerLauncherService"] as? Bool == true,
      info["SUEnableAutomaticChecks"] as? Bool == true,
      info["SUAutomaticallyUpdate"] as? Bool == true else {
    reject("missing or incorrect Sparkle settings")
}
let key = try Curve25519.Signing.PublicKey(rawRepresentation: keyData)
let feed = try Data(contentsOf: folder.appendingPathComponent("appcast.xml"))
guard let marker = feed.range(of: Data("<!-- sparkle-signatures:\n".utf8), options: .backwards) else {
    reject("unsigned feed")
}
let signedContent = feed.prefix(upTo: marker.lowerBound)
let block = String(decoding: feed[marker.upperBound...], as: UTF8.self)
func field(_ name: String) -> String? {
    block.split(separator: "\n").first { $0.hasPrefix(name + ":") }
        .map { $0.dropFirst(name.count + 1).trimmingCharacters(in: .whitespaces) }
}
guard field("length") == String(signedContent.count),
      let signature = field("edSignature").flatMap({ Data(base64Encoded: $0) }),
      key.isValidSignature(signature, for: signedContent) else {
    reject("bad feed signature")
}

let document = try XMLDocument(data: signedContent)
let items = try document.nodes(forXPath: "/rss/channel/item")
let archive = try Data(contentsOf: folder.appendingPathComponent("There.zip"), options: .mappedIfSafe)
guard items.count == 1, let item = items.first as? XMLElement,
      item.elements(forName: "sparkle:version").first?.stringValue == build,
      item.elements(forName: "sparkle:shortVersionString").first?.stringValue == version,
      let enclosure = item.elements(forName: "enclosure").first,
      enclosure.attribute(forName: "url")?.stringValue == "https://github.com/dena-sohrabi/There/releases/download/v\(version)/There.zip",
      enclosure.attribute(forName: "length")?.stringValue == String(archive.count),
      let encoded = enclosure.attribute(forName: "sparkle:edSignature")?.stringValue,
      let archiveSignature = Data(base64Encoded: encoded),
      key.isValidSignature(archiveSignature, for: archive) else {
    reject("incorrect version, download URL, size or archive signature")
}
print("Verified signed feed and archive for There \(version) (\(build))")
