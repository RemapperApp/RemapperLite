<p align="center"><img src="docs/images/logo.png" width="128" alt="Remapper"></p>

<h1 align="center">Remapper</h1>

<p align="center">English · <a href="README.zh-CN.md">中文</a></p>

<p align="center"><img src="docs/images/banner-en.png" alt="The free remapper for your Mac."></p>

<p align="center">
  <img src="docs/images/mouse.jpg" width="32%" alt="Mouse">
  <img src="docs/images/keyboard.jpg" width="32%" alt="Keyboard">
  <img src="docs/images/remote.jpg" width="32%" alt="Remote">
</p>

## About Remapper

**The free remapper for your Mac.** Give every spare button a job. One small native app for your mouse, keyboard and remote.

Remapper is a native Mac app that changes what the buttons on your mouse, keyboard and remote do. Each button can have one action for a press, one for a double press and one for a hold, with separate profiles per app.

- **Ready-made actions, no scripting** — Copy, close a tab, scroll, take a screenshot, change the volume. Every device picks from the same list.
- **Press, double press, hold** — Three gestures on one button, each with its own action. You set how fast a double press is.
- **Your own shortcuts** — Record any key combination and put it on a button. Press it once to record, that’s it.
- **Key Menus** — One button opens a small menu with up to 24 options. Pick with the arrow keys, confirm with OK.
- **Per-app profiles** — A device can switch profiles with the app in front. No profile for an app? The global one applies.
- **Hold to talk** — Hold a button to trigger the dictation key of your own input method. Remapper does not transcribe anything itself.
- **Macros** — Chain steps: open an app, wait for it, focus the text field, type. Then run them all from one button.
- **Backup and share** — Export your profiles to a JSON file and import them on another Mac.
- **Modifier combos** — Shortcuts with ⌘, ⌥, ⌃ and ⇧ can trigger an action too.
- **Signal Test** — See the signal a button sends. It stays in memory and is never saved.
- **Your language** — English and Chinese built in. Import a language pack for others.

macOS 14 or later · Apple silicon and Intel.

### Mouse, keyboard and remote

Connect over Bluetooth or USB, then add the device in Remapper. Devices you don’t add are left alone.

**Mouse** — Logitech M720: side buttons, thumb button, wheel press and tilt

![Remapper mouse settings](docs/images/ui-mouse-en.jpg)

**Keyboard** — EK75 keyboard: keys and knob, with a second set while Fn is held

![Remapper keyboard settings](docs/images/ui-keyboard-en.jpg)

**Remote** — Xiaomi Bluetooth remote: all 13 buttons, including power and voice

![Remapper remote settings](docs/images/ui-remote-en.jpg)

Other mice and keyboards use a plain list of buttons instead of a picture. We haven’t tested them all, so some buttons may not be recognized. Product names belong to their owners, who are not affiliated with Remapper.

**Download:** the full version and beta builds of Remapper are available from the official website, **<https://remapper.app>**.

## About this repository: Remapper Lite

The code in this repository is **Remapper Lite**, the edition published on the **Mac App Store**. It has fewer features than the full version of Remapper.

What Remapper Lite does:

- Remaps mouse side buttons, horizontal wheel tilt and keyboard shortcuts to other actions
- Press, double press and hold, each with its own action
- Ready-made actions and your own recorded shortcuts
- Modifier combos (⌘, ⌥, ⌃, ⇧) as triggers
- Per-app profiles, falling back to the global one
- Export and import profiles as JSON
- English and Chinese interface

It runs inside the App Sandbox and uses only public APIs (`CGEventTap`); it needs Input Monitoring and Accessibility permission. The App Store build is free with up to 3 keys per profile, and a one-time in-app purchase unlocks unlimited keys.

## Building

Requires macOS 14+ and Xcode 15+.

**Xcode:** open `RemapperLite.xcodeproj`, set your own Team under Signing & Capabilities (or change `DEVELOPMENT_TEAM` in `project.yml` and run `xcodegen generate`), choose Debug and press ⌘R. The scheme includes the local StoreKit configuration `RemapperLite.storekit`, so the in-app purchase can be tested locally.

**Command line:**

```sh
./build-appstore.sh   # produces dist-appstore/Remapper Lite.app
```

The script looks for certificates in your keychain: Apple Distribution for a store build, otherwise Apple Development, otherwise an ad-hoc signature (runs only on your own Mac). Machine-specific credentials are read from environment variables and never stored in the repo:

| Variable | Meaning |
| --- | --- |
| `PROFILE` | Path to the Mac App Store provisioning profile (required for store builds and `upload-appstore.sh`) |
| `SIGNING_KEYCHAIN` | Optional separate keychain (`.keychain-db`) holding the distribution key |
| `SIGNING_KEYCHAIN_PASS` / `SIGNING_KEYCHAIN_PASS_FILE` | Optional password for that keychain, or a file containing it |
| `DEV_SIGN` | Optional development identity (name or SHA-1) when no distribution certificate is present |
| `BUILD` | Build number, default 1 |

`upload-appstore.sh` archives and uploads to App Store Connect with the Apple account signed in to Xcode; only the app owner needs it.

Other: `python3 tools/lang.py` checks that every Chinese UI string has an English translation in `assets/en.json`.

If you distribute your own build, please use your own bundle identifier and team.

## License

[MIT](LICENSE) © 2026 HBB., Inc.
