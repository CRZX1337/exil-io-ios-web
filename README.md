# exil-io for iOS

The native way into the [exil-io](https://crzx.space/exil-io/) arena: a SwiftUI app with its own
start screen (nickname, skins, settings, local best values) that plays the open-source web game
full screen in a `WKWebView` on the same server — online against other people and the 60 computer
snakes, no browser chrome.

## What is native and what is the game

| Part | How |
| --- | --- |
| Start screen, nickname, skin picker, settings, best values, haptics | SwiftUI (`ExilApp`, `HomeView`, `SettingsView`, `AppModel`) |
| Arena, HUD, leaderboard, chat, death screen | The web game in `WKWebView` (`GameWebView`), loaded with `?app=1` |
| Bridge | The page posts `ready`, `hello`, `net`, `started`, `death`, `home`, `full`, `gpu-fallback` to `window.webkit.messageHandlers.exil` |

The `?app=1` mode lives in [exil-io-web](https://github.com/CRZX1337/exil-io-web): it hides the web
start card, joins automatically with the nickname and skin from the URL, and reports the run's end
back to the app. Without the parameter the page is exactly the normal browser game.

## Build

The repo ships a GitHub Actions workflow that produces an unsigned arm64 IPA
(`Build unsigned IPA` → artifact `exil-io-ios-web-ipa`, plus a release asset). It is unsigned by
design: sign it with Sideloadly/AltStore (free Apple ID, 7-day certificate), TrollStore, or a paid
developer certificate before installing.

Both workflows check out [CRZX1337/exil-io-web](https://github.com/CRZX1337/exil-io-web) and copy
its built `offline.html` into the app before building. **Push the web repo first, then this repo.**
The IPA and the simulator then contain the same game as the web build. `scripts/sync-web-offline.sh`
fails before copying if the page is under 195,000 bytes or lacks the current controls, so a stale
web main cannot silently ship the old game. The IPA gate checks the same size and markers inside
the built app.

A second workflow (`Simulator check`) builds for a simulator and captures the start screen,
the settings sheet and a live arena run. It runs only when started manually. It also uses the
refreshed offline page.

## Testing without a Mac

The IPA workflow is the build check: it compiles the app on a macOS runner. The `Simulator check`
workflow is the runtime check; start it manually. It installs the app and captures the start screen,
settings, online arena and offline game as a diagnostic artifact, not a release asset.

Two Windows tools can run or show the result:

- [vphone-windows](https://github.com/atomsprout/vphone-windows) boots a full virtual iPhone
  (iOS 27) on an x86-64 Windows PC and can install an unencrypted IPA. It is early: the docs ask
  for 16 GB RAM, a Vulkan GPU (NVIDIA is the tested case), a phone image made with WSL2, about
  12 GB of firmware and roughly two hours. Check the project docs before you start.
- [iphone-link](https://github.com/kelvindaniyar/iphone-link) mirrors and controls a physical
  iPhone from Windows over USB or Wi-Fi. It needs a connected iPhone and an installed, signed app;
  it does not replace the GitHub build.

## Settings

- **Renderer**: Auto (WebGPU, falls back to WebGL), WebGPU or WebGL.
- **Quality**: Sharp, Balanced, Fast — resolution scale of the arena.
- **Controls**: Drag (steer toward your finger) or Joystick (a stick appears under your thumb, push it to the rim to boost). Hold a second finger for boost in either mode. Smooth steering filters small movements, and rim boost can be switched off.
- **Server**: any exil-io server address; `https://crzx.space/exil-io/` by default.

## Offline

`Play offline` on the start screen runs the bundled single-file build
(`exil-io-ios-web/offline.html`, the same game with the simulation compiled to WebAssembly) from
the app itself: 60 computer snakes, no network, no server. The app pre-fills nickname and skin,
starts the run, hides the links that only make sense in a browser, and still reports the end of a
run back for haptics and the local best values. The repo includes a built copy for local Xcode
builds; the GitHub workflows refresh it from the web repo's `offline.html` before every build.

Settings apply on the next start. Online sessions use URL parameters. Offline sessions receive `window.exilOffline` at document start, before game initialization, without relying on file URL storage.

## Admin

Inside a running game: seven taps on the player count next to Home, or three fingers on the
arena. That asks for the server's admin password; the app hands the typed text to the page
once (`window.__exilAdmin.unlock`), the page sends only its sha256 to the server and the
panel opens over the arena. After that a small gear on the left edge reopens it. Nothing is
stored, no password is in the app or in this repository. The page side is documented in the
web repository (`exil-io-web/README.md`, section Admin).

## Structure

```
exil-io-ios-web/
  ExilApp.swift        app entry, root switch between home and game
  AppModel.swift       settings (UserDefaults), server status, stats, bridge API
  HomeView.swift       start screen, skins, mark, background
  SettingsView.swift   settings sheet and about sheet
  GameView.swift       game screen, join/error overlays, home button
  GameWebView.swift    WKWebView wrapper, message handler, navigation policy
  Theme.swift          palette, skins, random names
  Assets.xcassets      icon, accent colour, launch colour
  Info.plist           display name, orientations, local networking
  PrivacyInfo.xcprivacy  no tracking, no collected data
```

MIT, same licence as the game.
