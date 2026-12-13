import Foundation

// The feature list, restriction keys and model sets come from RemoveMacAI
// (github.com/omlahore/RemoveMacAI, MIT), which took the macOS 27 keys and
// sets from pared (github.com/4evy/pared, MIT).
//
// Dictation is deliberately not in this list. Nothing here sets a dictation
// key, and model removal refuses any asset set that is not listed below, so
// dictation's speech models are never touched.

/// A preference the profile forces while a feature is off.
struct ForcedPreference: Equatable {
  let domain: String
  let key: String
  let off: Bool
}

/// One Apple Intelligence feature, the switches that turn it off, and the
/// model sets it needs.
struct Feature {
  let id: String
  let title: String
  let restrictions: [String]
  let preferences: [ForcedPreference]
  let modelSets: [String]
  /// First macOS (major, minor) that has the feature. Older systems hide it.
  var since: (Int, Int) = (15, 1)

  var supported: Bool {
    let os = ProcessInfo.processInfo.operatingSystemVersion
    return (os.majorVersion, os.minorVersion) >= since
  }
}

/// A downloadable model set in Apple's asset service.
struct ModelSet {
  let name: String
  let assetType: String
  let title: String
}

enum Catalog {
  static let foundationModels = "com.apple.modelcatalog"
  static let visualModels = "com.apple.MobileAsset.UAF.FM.Visual"
  static let codeModels = "com.apple.MobileAsset.UAF.FM.CodeLM"
  static let cleanUpModels = "com.apple.MobileAsset.UAF.Photos.MagicCleanup"
  static let spatialModels = "com.apple.MobileAsset.UAF.Photos.SpatialPhotosRelive"

  static let modelSets: [ModelSet] = [
    ModelSet(
      name: foundationModels, assetType: "com.apple.MobileAsset.UAF.FM.GenerativeModels",
      title: "Apple Intelligence foundation models"),
    ModelSet(name: visualModels, assetType: visualModels, title: "Image and Genmoji models"),
    ModelSet(name: spatialModels, assetType: spatialModels, title: "Spatial Photos models"),
    ModelSet(name: cleanUpModels, assetType: cleanUpModels, title: "Photos Clean Up models"),
    ModelSet(name: codeModels, assetType: codeModels, title: "Xcode code completion models"),
  ]

  static let features: [Feature] = [
    Feature(
      id: "siri", title: "Siri", restrictions: ["allowAssistant"],
      preferences: [
        ForcedPreference(domain: "com.apple.assistant.support", key: "Assistant Enabled", off: false),
        ForcedPreference(domain: "com.apple.Siri", key: "StatusMenuVisible", off: false),
        ForcedPreference(domain: "com.apple.Siri", key: "VoiceTriggerUserEnabled", off: false),
      ], modelSets: [foundationModels]),
    Feature(
      id: "chatgpt", title: "ChatGPT and other AI extensions",
      restrictions: ["allowExternalIntelligenceIntegrations", "allowExternalIntelligenceIntegrationsSignIn"],
      preferences: [], modelSets: [], since: (15, 2)),
    Feature(
      id: "writing-tools", title: "Writing Tools", restrictions: ["allowWritingTools"],
      preferences: [], modelSets: [foundationModels]),
    Feature(
      id: "genmoji", title: "Genmoji", restrictions: ["allowGenmoji"], preferences: [],
      modelSets: [foundationModels, visualModels]),
    Feature(
      id: "image-playground", title: "Image Playground", restrictions: ["allowImagePlayground"],
      preferences: [], modelSets: [foundationModels, visualModels]),
    Feature(
      id: "mail", title: "Mail summaries and smart replies",
      restrictions: ["allowMailSummary", "allowMailSmartReplies"],
      preferences: [
        ForcedPreference(domain: "group.com.apple.mail", key: "DisableAutomaticMessageSummarization", off: true),
        ForcedPreference(domain: "group.com.apple.mail", key: "PersonalizedSmartReplies", off: false),
      ], modelSets: [foundationModels]),
    Feature(
      id: "notification-summaries", title: "Notification summaries", restrictions: [],
      preferences: [ForcedPreference(domain: "group.com.apple.usernoted", key: "summarize_previews", off: false)],
      modelSets: [foundationModels]),
    Feature(
      id: "messages-summaries", title: "Messages summaries", restrictions: [],
      preferences: [ForcedPreference(domain: "com.apple.MobileSMS", key: "messageSummarizationEnabled", off: false)],
      modelSets: [foundationModels]),
    Feature(
      id: "safari-summaries", title: "Safari summaries", restrictions: ["allowSafariSummary"],
      preferences: [], modelSets: [foundationModels], since: (15, 4)),
    Feature(
      id: "notes-summaries", title: "Notes transcription summaries",
      restrictions: ["allowNotesTranscriptionSummary"], preferences: [],
      modelSets: [foundationModels], since: (15, 3)),
    Feature(
      id: "inline-predictions", title: "Inline text predictions", restrictions: [],
      preferences: [ForcedPreference(domain: ".GlobalPreferences", key: "NSAutomaticInlinePredictionEnabled", off: false)],
      modelSets: []),
    Feature(
      id: "spatial-photos", title: "Spatial Photos", restrictions: [],
      preferences: [ForcedPreference(domain: "com.apple.spatialphotosrelive", key: "LocallyDisabled", off: true)],
      modelSets: [spatialModels], since: (26, 0)),
    Feature(
      id: "photos-clean-up", title: "Photos Clean Up", restrictions: [], preferences: [],
      modelSets: [cleanUpModels]),
    Feature(
      id: "xcode-completion", title: "Xcode predictive code completion", restrictions: [],
      preferences: [], modelSets: [codeModels]),
  ]

  static func feature(_ id: String) -> Feature? { features.first { $0.id == id } }
  static func modelSet(_ name: String) -> ModelSet? { modelSets.first { $0.name == name } }

  static var availableFeatures: [Feature] { features.filter(\.supported) }

  static var availableModelSets: [ModelSet] {
    modelSets.filter { set in availableFeatures.contains { $0.modelSets.contains(set.name) } }
  }

  /// Model sets that no kept feature needs. A set a kept feature uses stays.
  static func setsToRemove(keeping kept: Set<String>) -> [String] {
    availableModelSets.map(\.name).filter { set in
      let users = availableFeatures.filter { $0.modelSets.contains(set) }
      return !users.isEmpty && users.allSatisfy { !kept.contains($0.id) }
    }
  }
}
