# AIOff

Turn Apple Intelligence off on macOS and delete its models (about 8 GB). **Dictation is left alone.**

A stripped-down fork of [RemoveMacAI](https://github.com/omlahore/RemoveMacAI) (MIT). Same proven technique, without the extras:

- **Kept:** turning off the Apple Intelligence features, blocking their models from downloading again, deleting the models already on disk.
- **Removed:** the Pro tier and license checks, the update checker, background agents, Finder/Dock/typing/privacy tweaks, background-item management, the iPhone/iPad export, translations, and the SwiftUI app.
- **Network:** none. The app makes no network requests.
- **No developer certificate needed:** you build it yourself and it is ad-hoc signed on your Mac.

## What it turns off

Siri, ChatGPT and other AI extensions, Writing Tools, Genmoji, Image Playground, Mail summaries and smart replies, notification summaries, Messages summaries, Safari summaries, Notes transcription summaries, inline text predictions, Spatial Photos, Photos Clean Up, Xcode predictive code completion. Untick any you want to keep.

Dictation is not in the list: no dictation or speech setting is written, and model deletion refuses any asset set outside the list above, so dictation's speech models are never touched. `aioff selftest` checks this.

## About the "profile"

macOS only lets you lock these settings with a **configuration profile**. AIOff writes a plain, unsigned `.mobileconfig` file to your Downloads folder. It contains no certificate, no MDM enrollment and no code: only "restriction = off" values and a download block for the models. You can open it in a text editor before installing it. macOS will not install it until you approve it in **System Settings > General > Device Management**, and removing it there undoes everything.

## Build and use

Needs only the Xcode Command Line Tools (`xcode-select --install`), not the full Xcode.

```bash
git clone https://github.com/lorenzolade/apple-intelligence-off.git
cd apple-intelligence-off
tools/build-app.sh
open .build/AIOff.app
```

1. **Install profile…** writes the profile and opens System Settings. Double-click "AIOff" there and choose Install.
2. **Delete models** asks macOS's asset service to remove the models no kept feature needs.
3. **Undo…** opens Device Management; remove the "AIOff" profile and everything comes back (models download again on their own).

Command line, same binary:

```bash
.build/AIOff.app/Contents/MacOS/AIOff status
.build/AIOff.app/Contents/MacOS/AIOff profile --keep siri
.build/AIOff.app/Contents/MacOS/AIOff delete-models
.build/AIOff.app/Contents/MacOS/AIOff selftest
```

## Credits

Feature keys, model sets and the asset-service bridge (`Sources/UAF`) come from [RemoveMacAI](https://github.com/omlahore/RemoveMacAI) by omlahore, which builds on [pared](https://github.com/4evy/pared) by 4evy. Both MIT. See `LICENSE` and `THIRD-PARTY-NOTICES.md`.
