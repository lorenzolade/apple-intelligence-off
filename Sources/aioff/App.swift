import AppKit

/// One small window: a checkbox per feature (checked = turn it off), the
/// model space on disk, and three buttons. No settings, no network, no
/// background agents.
final class AppController: NSObject, NSApplicationDelegate {
  private var window: NSWindow!
  private var boxes: [(Feature, NSButton)] = []
  private let modelsLabel = NSTextField(labelWithString: "")
  private let message = NSTextField(wrappingLabelWithString: "")
  private var buttons: [NSButton] = []

  func applicationDidFinishLaunching(_ note: Notification) {
    buildMenu()
    let stack = NSStackView()
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 6
    stack.edgeInsets = NSEdgeInsets(top: 20, left: 22, bottom: 20, right: 22)

    let title = NSTextField(labelWithString: "Turn off Apple Intelligence")
    title.font = .boldSystemFont(ofSize: 17)
    stack.addArrangedSubview(title)
    let sub = NSTextField(wrappingLabelWithString:
      "Checked features are turned off. Dictation is never touched.")
    sub.textColor = .secondaryLabelColor
    stack.addArrangedSubview(sub)
    stack.setCustomSpacing(14, after: sub)

    let kept = Profile.installedKept()
    for feature in Catalog.availableFeatures {
      let box = NSButton(checkboxWithTitle: "", target: nil, action: nil)
      box.state = (kept?.contains(feature.id) ?? false) ? .off : .on
      boxes.append((feature, box))
      stack.addArrangedSubview(box)
    }
    stack.setCustomSpacing(14, after: boxes.last!.1)

    modelsLabel.font = .systemFont(ofSize: 12)
    stack.addArrangedSubview(modelsLabel)
    stack.setCustomSpacing(14, after: modelsLabel)

    let row = NSStackView(views: [
      button("1. Install profile…", #selector(installProfile)),
      button("2. Delete models", #selector(deleteModels)),
      button("Undo…", #selector(undo)),
    ])
    row.spacing = 8
    stack.addArrangedSubview(row)

    message.textColor = .secondaryLabelColor
    message.font = .systemFont(ofSize: 12)
    message.preferredMaxLayoutWidth = 420
    stack.addArrangedSubview(message)

    window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 464, height: 10),
      styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
    window.title = "AIOff"
    window.contentView = stack
    window.center()
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    refresh()
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }

  func applicationDidBecomeActive(_ note: Notification) {
    if window != nil { refresh() }  // e.g. after approving the profile in System Settings
  }

  private func button(_ title: String, _ action: Selector) -> NSButton {
    let b = NSButton(title: title, target: self, action: action)
    b.bezelStyle = .rounded
    buttons.append(b)
    return b
  }

  private func buildMenu() {
    let menu = NSMenu()
    let appItem = NSMenuItem()
    appItem.submenu = NSMenu()
    appItem.submenu!.addItem(withTitle: "Quit AIOff", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    menu.addItem(appItem)
    NSApp.mainMenu = menu
  }

  /// Features the person wants to keep on (unchecked boxes).
  private var kept: Set<String> { Set(boxes.filter { $0.1.state == .off }.map(\.0.id)) }

  private func refresh() {
    for (feature, box) in boxes {
      box.title = "\(feature.title)  —  now \(Status.of(feature).label)"
    }
    let installed = Profile.installedKept() != nil
    if let sizes = Models.sizes() {
      let total = sizes.values.reduce(0, +)
      modelsLabel.stringValue = "Apple Intelligence models on disk: \(formatBytes(total))"
        + (installed ? "  ·  profile installed" : "  ·  profile not installed")
    } else {
      modelsLabel.stringValue = "Model sizes unavailable on this macOS"
    }
  }

  @objc private func installProfile() {
    do {
      let url = try Profile.present(keeping: kept)
      Profile.openSettings()
      message.stringValue =
        "Wrote \(url.lastPathComponent) to Downloads. In System Settings > General > Device Management, double-click “AIOff” and choose Install. Then come back and press Delete models."
    } catch {
      message.stringValue = "Could not write the profile: \(error.localizedDescription)"
    }
  }

  @objc private func deleteModels() {
    if Profile.installedKept() == nil {
      let alert = NSAlert()
      alert.messageText = "Install the profile first?"
      alert.informativeText = "Without the profile, macOS will download the models again. Delete them anyway?"
      alert.addButton(withTitle: "Cancel")
      alert.addButton(withTitle: "Delete anyway")
      guard alert.runModal() == .alertSecondButtonReturn else { return }
    }
    let sizes = Models.sizes()
    let sets = Catalog.setsToRemove(keeping: kept).filter { (sizes?[$0] ?? 1) > 0 }
    guard !sets.isEmpty else {
      message.stringValue = "No models to delete."
      return
    }
    buttons.forEach { $0.isEnabled = false }
    message.stringValue = "Deleting models… this can take a minute."
    DispatchQueue.global().async {
      let result: String
      do {
        let failed = try Models.remove(sets)
        result = failed.isEmpty ? "Models deleted." :
          "Some models stayed:\n" + failed.map { "• \($0.0): \($0.1)" }.joined(separator: "\n")
      } catch {
        result = "Could not delete models: \(error)"
      }
      DispatchQueue.main.async {
        self.buttons.forEach { $0.isEnabled = true }
        self.message.stringValue = result
        self.refresh()
      }
    }
  }

  @objc private func undo() {
    Profile.openSettings()
    message.stringValue =
      "To turn everything back on, select “AIOff” in Device Management and click the minus (−) button. Models download again on their own."
  }
}

func runApp() -> Never {
  let app = NSApplication.shared
  let controller = AppController()
  app.delegate = controller
  app.setActivationPolicy(.regular)
  app.run()
  exit(0)
}
