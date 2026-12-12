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

A second workflow (`Simulator screenshots`) builds for a simulator and captures the start screen,
the settings sheet and a live arena run.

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
run back for haptics and the local best values. To refresh it, copy `offline.html` from
[exil-io-web](https://github.com/CRZX1337/exil-io-web) (built by its `build.sh`) into the app folder.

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
