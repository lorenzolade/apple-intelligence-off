import Foundation

let usage = """
  aioff: turn Apple Intelligence off on macOS and delete its models. Dictation is not touched.

    aioff                         open the app
    aioff status                  show each feature and model space on disk
    aioff profile [--keep a,b]    write ~/Downloads/AIOff.mobileconfig and open it for approval
        --out <file>              write the profile there instead, don't open it
    aioff delete-models [--keep a,b]
                                  delete the models no kept feature needs
    aioff undo                    open System Settings to remove the profile
    aioff selftest                run the built-in checks (changes nothing)

  Feature names for --keep: \(Catalog.availableFeatures.map(\.id).joined(separator: ", "))

  """

var args = Array(CommandLine.arguments.dropFirst())
// Finder can pass -psn_… when it launches the app.
args.removeAll { $0.hasPrefix("-psn") }

func option(_ name: String) -> String? {
  guard let i = args.firstIndex(of: name) else { return nil }
  guard i + 1 < args.count else { fail("\(name) needs a value") }
  defer { args.removeSubrange(i...(i + 1)) }
  return args[i + 1]
}

func fail(_ text: String) -> Never {
  FileHandle.standardError.write(Data("error: \(text)\n".utf8))
  exit(1)
}

func keepList() -> Set<String> {
  guard let raw = option("--keep") else { return [] }
  let ids = Set(raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
  for id in ids where Catalog.feature(id) == nil { fail("unknown feature \(id)") }
  return ids
}

guard let command = args.first else { runApp() }
args.removeFirst()

switch command {
case "status":
  for feature in Catalog.availableFeatures {
    print(feature.title.padding(toLength: 36, withPad: " ", startingAt: 0) + Status.of(feature).label)
  }
  print("")
  if let kept = Profile.installedKept() {
    print("Profile: installed" + (kept.isEmpty ? "" : " (keeps \(kept.sorted().joined(separator: ", ")))"))
  } else {
    print("Profile: not installed")
  }
  if let sizes = Models.sizes() {
    for set in Catalog.availableModelSets {
      print("  " + set.title.padding(toLength: 40, withPad: " ", startingAt: 0) + formatBytes(sizes[set.name] ?? 0))
    }
    print("Models on disk: \(formatBytes(sizes.values.reduce(0, +)))")
  } else {
    print("Models on disk: unknown")
  }

case "profile":
  let kept = keepList()
  if let out = option("--out") {
    do { try Profile.data(keeping: kept).write(to: URL(fileURLWithPath: out)) } catch { fail("\(error)") }
    print("Wrote \(out)")
  } else {
    do { print("Wrote \(try Profile.present(keeping: kept).path)") } catch { fail("\(error)") }
    Profile.openSettings()
    print("Approve it in System Settings > General > Device Management, then run: aioff delete-models")
  }

case "delete-models":
  let kept = keepList()
  if Profile.installedKept() == nil {
    print("Note: the profile is not installed, so macOS may download these again.")
  }
  let sizes = Models.sizes()
  let sets = Catalog.setsToRemove(keeping: kept).filter { (sizes?[$0] ?? 1) > 0 }
  if sets.isEmpty {
    print("No models to delete.")
    exit(0)
  }
  print("Deleting: " + sets.compactMap { Catalog.modelSet($0)?.title }.joined(separator: ", "))
  do {
    let failed = try Models.remove(sets)
    for (title, reason) in failed { print("  \(title): \(reason)") }
    print(failed.isEmpty ? "Done." : "Some models stayed.")
    exit(failed.isEmpty ? 0 : 1)
  } catch {
    fail("\(error)")
  }

case "undo":
  Profile.openSettings()
  print("Select “AIOff” in Device Management and click the minus (−) button.")

case "selftest":
  exit(selfTest() ? 0 : 1)

case "help", "-h", "--help":
  print(usage)

default:
  fail("unknown command \(command)\n\n\(usage)")
}
