import AppKit
import CryptoKit
import Foundation

/// The configuration profile that turns the features off.
///
/// This is a plain, unsigned .mobileconfig written on this Mac. It holds no
/// certificate, no MDM enrollment and no code. macOS only installs it after
/// you approve it in System Settings > General > Device Management, and
/// removing it there undoes everything it set.
enum Profile {
  static let identifier = "io.github.lorenzolade.aioff"
  static var file: URL {
    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads/AIOff.mobileconfig")
  }

  // Point the asset service at a folder that doesn't exist for each removed
  // set, so a download fails instead of refilling the disk (technique from
  // pared / RemoveMacAI). It stays on Apple's server, because macOS gives up
  // at once when a server refuses a file but retries a closed port for hours.
  static let downloadDomain = "com.apple.MobileAsset"
  static let downloadKeyPrefix = "DownloadServerBaseURLOverride-"
  static let blockedURL = "https://updates.cdn-apple.com/aioff-blocked/"

  static func downloadKey(_ set: ModelSet) -> String { downloadKeyPrefix + set.assetType }

  /// The profile that turns off every available feature except `kept`.
  static func data(keeping kept: Set<String>) throws -> Data {
    var restrictions: [String: Any] = payload(
      type: "com.apple.applicationaccess", suffix: "restrictions", name: "Restrictions")
    var forced: [String: [String: Any]] = [:]

    for feature in Catalog.availableFeatures where !kept.contains(feature.id) {
      for key in feature.restrictions { restrictions[key] = false }
      for pref in feature.preferences { forced[pref.domain, default: [:]][pref.key] = pref.off }
    }
    for name in Catalog.setsToRemove(keeping: kept) {
      guard let set = Catalog.modelSet(name) else { continue }
      forced[downloadDomain, default: [:]][downloadKey(set)] = blockedURL
    }
    // A marker so `status` can tell the profile is installed and what it keeps.
    forced[identifier] = ["installed": true, "kept": kept.sorted().joined(separator: ",")]

    let preferences = forced.keys.sorted().map { domain -> [String: Any] in
      var p = payload(
        type: "com.apple.ManagedClient.preferences", suffix: "preferences." + domain,
        name: "Forced settings: \(domain)")
      p["PayloadContent"] = [domain: ["Forced": [["mcx_preference_settings": forced[domain]!]]]]
      return p
    }
    let hasRestrictions = restrictions.keys.contains { $0.hasPrefix("allow") }
    let profile: [String: Any] = [
      "PayloadType": "Configuration",
      "PayloadVersion": 1,
      "PayloadIdentifier": identifier,
      "PayloadUUID": uuid(identifier),
      "PayloadDisplayName": "AIOff: Apple Intelligence off",
      "PayloadDescription":
        "Turns off Apple Intelligence features and stops their models downloading again. Dictation is not affected. Remove this profile to undo.",
      "PayloadOrganization": "AIOff",
      "PayloadScope": "System",
      "PayloadRemovalDisallowed": false,
      "PayloadContent": (hasRestrictions ? [restrictions] : []) + preferences,
    ]
    return try PropertyListSerialization.data(fromPropertyList: profile, format: .xml, options: 0)
  }

  private static func payload(type: String, suffix: String, name: String) -> [String: Any] {
    let id = identifier + "." + suffix
    return [
      "PayloadType": type, "PayloadVersion": 1, "PayloadIdentifier": id,
      "PayloadUUID": uuid(id), "PayloadDisplayName": name,
    ]
  }

  /// A stable UUID per payload, so a new profile replaces the old one.
  static func uuid(_ name: String) -> String {
    var b = Array(Insecure.SHA1.hash(data: Data(name.utf8)).prefix(16))
    b[6] = (b[6] & 0x0F) | 0x50
    b[8] = (b[8] & 0x3F) | 0x80
    return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
      b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15])).uuidString
  }

  /// The features the installed profile keeps on, or nil when it isn't installed.
  static func installedKept() -> Set<String>? {
    let domain = identifier as CFString
    CFPreferencesAppSynchronize(domain)
    guard CFPreferencesAppValueIsForced("installed" as CFString, domain) else { return nil }
    let s = CFPreferencesCopyAppValue("kept" as CFString, domain) as? String ?? ""
    return Set(s.split(separator: ",").map(String.init))
  }

  /// Writes the profile to Downloads and opens it, so System Settings asks you to approve it.
  @discardableResult
  static func present(keeping kept: Set<String>) throws -> URL {
    try data(keeping: kept).write(to: file, options: .atomic)
    NSWorkspace.shared.open(file)
    return file
  }

  /// Opens System Settings where profiles are approved and removed.
  static func openSettings() {
    let pane = "x-apple.systempreferences:com.apple.Profiles-Settings.extension"
    NSWorkspace.shared.open(URL(string: pane)!)
  }
}
