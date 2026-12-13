import Foundation

/// Checks that change nothing on the Mac: profile contents, the model-set
/// rules, and that nothing dictation-related is ever written.
func selfTest() -> Bool {
  var failures = 0
  func check(_ ok: Bool, _ what: String) {
    print((ok ? "  ok    " : "  FAIL  ") + what)
    if !ok { failures += 1 }
  }

  func profile(_ kept: Set<String>) -> [String: Any] {
    let data = try! Profile.data(keeping: kept)
    return try! PropertyListSerialization.propertyList(from: data, format: nil) as! [String: Any]
  }
  func restrictions(_ p: [String: Any]) -> [String: Any] {
    (p["PayloadContent"] as! [[String: Any]]).first { $0["PayloadType"] as? String == "com.apple.applicationaccess" } ?? [:]
  }
  func forced(_ p: [String: Any]) -> [String: [String: Any]] {
    var out: [String: [String: Any]] = [:]
    for payload in p["PayloadContent"] as! [[String: Any]] {
      guard let content = payload["PayloadContent"] as? [String: Any] else { continue }
      for (domain, v) in content {
        let settings = ((v as? [String: Any])?["Forced"] as? [[String: Any]])?.first?["mcx_preference_settings"]
        out[domain] = settings as? [String: Any]
      }
    }
    return out
  }

  let all = profile([])
  check(all["PayloadIdentifier"] as? String == Profile.identifier, "profile has our identifier")
  check(all["PayloadRemovalDisallowed"] as? Bool == false, "profile can be removed by the user")
  let r = restrictions(all)
  check(r["allowWritingTools"] as? Bool == false, "Writing Tools restricted when nothing is kept")
  check(r["allowAssistant"] as? Bool == false, "Siri restricted when nothing is kept")
  let blocks = forced(all)[Profile.downloadDomain] ?? [:]
  check(blocks.count == Catalog.availableModelSets.count, "every available model set is blocked from downloading")
  check(blocks.values.allSatisfy { ($0 as? String) == Profile.blockedURL }, "download block points at Apple's server")

  // Keeping Siri keeps the foundation models it needs, but still blocks image models.
  let keepSiri = profile(["siri"])
  check(restrictions(keepSiri)["allowAssistant"] == nil, "a kept feature is not restricted")
  let siriBlocks = forced(keepSiri)[Profile.downloadDomain] ?? [:]
  let foundation = Profile.downloadKey(Catalog.modelSet(Catalog.foundationModels)!)
  let visual = Profile.downloadKey(Catalog.modelSet(Catalog.visualModels)!)
  check(siriBlocks[foundation] == nil, "models a kept feature needs are not blocked")
  check(siriBlocks[visual] != nil, "models no kept feature needs are still blocked")
  check(!Catalog.setsToRemove(keeping: ["siri"]).contains(Catalog.foundationModels),
    "models a kept feature needs are not deleted")

  // Dictation must never be touched.
  let keys = Array(r.keys) + forced(all).flatMap { [$0.key] + Array($0.value.keys) }
  check(!keys.contains { $0.lowercased().contains("dictation") || $0.lowercased().contains("speech") },
    "the profile sets no dictation or speech key")
  check(!Catalog.modelSets.contains { $0.assetType.lowercased().contains("speech") || $0.assetType.lowercased().contains("dictation") },
    "no speech or dictation model set is in the catalog")

  // Removal refuses anything it shouldn't send to the asset service.
  check((try? Models.remove([])) == nil, "an empty removal list is refused")
  check((try? Models.remove(["com.apple.MobileAsset.Speech"])) == nil, "a set outside the catalog is refused")

  // Inventory parsing.
  let inv = Models.parseInventory(["SystemAssets": [
    ["isPresentOnDevice": true, "metadata": ["AssetType": "a", "_UnarchivedSize": 10]],
    ["isPresentOnDevice": true, "metadata": ["AssetType": "a", "com.apple.UnifiedAssetFramework.UnarchivedSize": "5"]],
    ["isPresentOnDevice": false, "metadata": ["AssetType": "a", "_UnarchivedSize": 100]],
  ]])
  check(inv["a"] == 15, "inventory adds present assets only")

  print(failures == 0 ? "All checks passed." : "\(failures) check(s) failed.")
  return failures == 0
}
