import Foundation
import UAF

/// Apple's asset service: how much of each model set is on disk, and removing it.
enum Models {
  static func available() -> Bool { UAFLoad() && UAFAssetType(Catalog.foundationModels) != nil }

  /// Bytes of present assets by asset type, from the asset service's inventory.
  static func parseInventory(_ info: [String: Any]) -> [String: Int64] {
    var bytes: [String: Int64] = [:]
    for asset in info["SystemAssets"] as? [[String: Any]] ?? [] {
      guard asset["isPresentOnDevice"] as? Bool == true,
        let meta = asset["metadata"] as? [String: Any],
        let type = meta["AssetType"] as? String
      else { continue }
      let size = meta["com.apple.UnifiedAssetFramework.UnarchivedSize"] ?? meta["_UnarchivedSize"]
      bytes[type, default: 0] += Int64("\(size ?? 0)") ?? 0
    }
    return bytes
  }

  static func inventory() -> [String: Int64]? {
    guard UAFLoad() else { return nil }
    var error: NSError?
    return UAFInformation(&error).map { parseInventory($0 as? [String: Any] ?? [:]) }
  }

  /// Bytes on disk for each catalog set, or nil when the service does not say.
  static func sizes() -> [String: Int64]? {
    guard let inventory = inventory() else { return nil }
    var out: [String: Int64] = [:]
    for set in Catalog.modelSets { out[set.name] = inventory[set.assetType] ?? 0 }
    return out
  }

  /// Removes the downloaded models of these sets, one request per set. Only
  /// catalog sets whose asset type still matches are sent; an empty or unknown
  /// list is refused (the service reads an empty list as "every set").
  /// Returns the sets that stayed, with the reason.
  static func remove(_ sets: [String], timeout: TimeInterval = 120) throws -> [(String, String)] {
    guard !sets.isEmpty else { throw Failure("no model sets selected") }
    var failed: [(String, String)] = []
    for name in sets {
      guard let known = Catalog.modelSet(name) else { throw Failure("unknown model set \(name)") }
      guard UAFAssetType(name) == known.assetType else {
        failed.append((known.title, "not found on this version of macOS, left alone"))
        continue
      }
      var outcome = reset(name, timeout: timeout)
      for delay in [5.0, 15.0] where outcome == "locked" {
        Thread.sleep(forTimeInterval: delay)
        outcome = reset(name, timeout: timeout)
      }
      if outcome == "locked" {
        failed.append((known.title, "macOS is still using them. Restart and try again."))
      } else if let outcome, (sizes()?[name] ?? 1) > 0 {
        // The service can report an error (often UnifiedAssetFramework -1)
        // after it has removed the files, so only a set still on disk failed.
        failed.append((known.title, outcome))
      }
    }
    return failed
  }

  /// nil on success, "locked" when the set is in use, otherwise the error.
  private static func reset(_ name: String, timeout: TimeInterval) -> String? {
    let done = DispatchSemaphore(value: 0)
    var failure: NSError?
    UAFResetAssetSets([name]) { error in
      failure = error as NSError?
      done.signal()
    }
    if done.wait(timeout: .now() + timeout) != .success { return "no answer in \(Int(timeout)) seconds" }
    guard let failure else { return nil }
    if failure.userInfo["currentLockUsage"] != nil || failure.localizedDescription.contains("current locks") {
      return "locked"
    }
    return failure.localizedDescription
  }
}

/// Whether a feature is currently off.
enum Status {
  case lockedOff, off, on

  var label: String {
    switch self {
    case .lockedOff: return "off (locked)"
    case .off: return "off"
    case .on: return "on"
    }
  }

  static func of(_ feature: Feature) -> Status {
    let switches = feature.restrictions.count + feature.preferences.count
    if switches > 0,
      feature.restrictions.allSatisfy({ forced("com.apple.applicationaccess", $0, false) }),
      feature.preferences.allSatisfy({ forced($0.domain, $0.key, $0.off) })
    {
      return .lockedOff
    }
    // Model-only features count as locked off while the profile blocks their models.
    if switches == 0, let kept = Profile.installedKept(), !kept.contains(feature.id) { return .lockedOff }
    if !feature.preferences.isEmpty, feature.preferences.allSatisfy({ value($0.domain, $0.key) == $0.off }) {
      return .off
    }
    return .on
  }

  private static func app(_ domain: String) -> CFString {
    domain == ".GlobalPreferences" ? kCFPreferencesAnyApplication : domain as CFString
  }

  static func value(_ domain: String, _ key: String) -> Bool? {
    CFPreferencesAppSynchronize(app(domain))
    return CFPreferencesCopyAppValue(key as CFString, app(domain)) as? Bool
  }

  static func forced(_ domain: String, _ key: String, _ v: Bool) -> Bool {
    CFPreferencesAppSynchronize(app(domain))
    return CFPreferencesAppValueIsForced(key as CFString, app(domain)) && value(domain, key) == v
  }
}

struct Failure: Error, CustomStringConvertible {
  let description: String
  init(_ description: String) { self.description = description }
}

func formatBytes(_ n: Int64) -> String {
  ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
}
