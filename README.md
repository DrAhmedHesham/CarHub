<p align="center">
  <img src="assets/icon.png" width="132" alt="CarHub icon">
</p>

<h1 align="center">CarHub</h1>

<p align="center"><b>Every app, on CarPlay.</b></p>

<p align="center">
  <img src="https://img.shields.io/badge/version-1.0.5-30d158?style=flat-square" alt="version 1.0.5">
  <img src="https://img.shields.io/badge/iOS-15%E2%80%9318-111111?style=flat-square&logo=apple&logoColor=white" alt="iOS 15 to 18">
  <img src="https://img.shields.io/badge/jailbreak-rootless-0a84ff?style=flat-square" alt="rootless">
  <img src="https://img.shields.io/badge/tested-iOS%2016.5-30d158?style=flat-square" alt="tested on iOS 16.5">
  <img src="https://img.shields.io/badge/built%20with-Theos-e07b39?style=flat-square" alt="built with Theos">
</p>

<p align="center">
  Put any app on your car's display with its full interface, touch and all.<br>
  Turn it on, pick your apps, drive.
</p>

<p align="center">
  <img src="assets/screenshots/home.png" width="31%" alt="CarHub home in Settings">&nbsp;
  <img src="assets/screenshots/apps.png" width="31%" alt="Choosing apps for the car">&nbsp;
  <img src="assets/screenshots/app.png" width="31%" alt="An app's car display settings">
</p>

<p align="center">
  <a href="#highlights">Highlights</a> ·
  <a href="#settings">Settings</a> ·
  <a href="#install">Install</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="#changelog">Changelog</a>
</p>

---

## Highlights

| Feature | What it does |
|---|---|
| **Any app, full screen** | Pick an app and it shows up on the CarPlay home screen with its real interface. Touch, keyboard, video and menus all work. |
| **Instant** | Turn an app on or off and its icon appears or disappears on the car right away, on the first page. No respring, no reconnect. |
| **Phone and car hand-off** | Open the app on your iPhone and it moves there; the car shows a card to bring it back. Leave it on the phone and it returns to the car. |
| **Fits any car** | Auto orientation and scale adapt to each car's screen and each app, with Wide, Tall and manual scale when you want them and a live preview. Changes show on the car as you make them. |
| **Fill Screen for video** | Zoom video to cover the whole car display instead of sitting between black bars. |
| **Video Delay** | Many cars play sound later than the picture. A slider on each app's page lines them up again. |
| **Stable by design** | Crash-loop protection switches CarHub off if CarPlay keeps restarting, and the app itself is never modified. |
| **Light on battery** | No background timers, nothing running in apps you have not enabled, and work only happens when something changes. |

## Settings

**Home.** A status banner, the main switch, your car apps at a glance, and Help & Logs.

**Apps.** Every app as an icon grid, your car apps first. Tap an app to add it; tap an app that is on your car to customize it. Search finds any app, and adding a video app offers a one-tap video setup.

**Customize.** A live preview of your car screen with Orientation, Interface and Scale (Auto by default), Fill Screen with Video, the app's own Video Delay, Presets, Reset and Remove from CarPlay.

## Requirements

| Requirement | Supported |
|---|---|
| **iOS** | 15.0 to 18.x |
| **Jailbreak** | Rootless (Dopamine, palera1n and similar) |
| **Dependencies** | ElleKit or Substrate, PreferenceLoader |
| **Recommended** | [libSandy](https://github.com/opa334/libSandy) |

CarHub replaces CarSurf (`com.pavunato.carsurf`) when installed and keeps its settings.

## Install

Download the latest `.deb` from [Releases](https://github.com/DrAhmedHesham/CarHub/releases/latest), open it in Sileo, Zebra or Filza, and respring.

Or build it yourself with [Theos](https://theos.dev) and an iOS 16.5 or newer SDK:

```sh
export THEOS=~/theos
make package FINALPACKAGE=1
```

Copy the package to your device and install it:

```sh
DEB=$(ls -t packages/*.deb | head -1)
scp "$DEB" root@<device>:/tmp/carhub.deb
ssh root@<device> 'dpkg -i /tmp/carhub.deb && killall -9 SpringBoard'
```

Open **Settings > CarHub**, switch it on, then open **Apps** and tap the apps you want on your car. Tap one again to customize it.

## Known issues

- **Scale below 1x and video.** Shrinking an app below 1x makes its window larger than the car screen, and some video players (IPTV Smarters, for one) stop drawing frames. Auto always uses 1x; keep video apps at 1x or above.
- **Apps with their own video engine.** Fill Screen works on Apple's video layers (YouTube and most players). Apps that draw video themselves, like IPTV Smarters, ignore it; use the app's own aspect ratio button instead.
- **iPad interface.** Not every iPhone app copes with the iPad layout. Some lay out oddly and some quit at launch. If an app quits right after launch twice in a row with iPad, CarHub falls back to iPhone for it; switch Interface to iPhone and back to try again. Interface changes apply the next time the app opens.
- **One screen at a time.** Apps that only support one window (most of them, including YouTube) show either on the car or on the iPhone. Opening one on the iPhone hands it over, and it returns to the car when you leave it.
- **Slow first launch.** Opening a large app from the car on a cold start can show its icon for a few seconds while it builds its first screen.
- **Adding apps on iOS 16 and 17.** Where CarPlay cannot refresh its home screen in place, CarHub restarts the CarPlay home screen once, so it blinks briefly when you add or remove an app.
- **Drag gestures belong to the app.** Swiping an app's screen sideways on the car can open its own side menu (IPTV Smarters does this). That is the app's gesture, not CarHub.
- **Heat.** Video on CarPlay keeps the phone encoding a video stream for the car, which warms it on any setup. CarHub adds very little on top of that.
- **Other SpringBoard tweaks.** Some tweaks that hook SpringBoard or CarPlay (PanoramicView, for example) have caused watchdog hangs alongside CarHub. If CarPlay freezes or CarHub turns itself off, try without them.
- **Rootless only.** Rootful and roothide jailbreaks are not supported.

> [!WARNING]
> CarHub puts full app interfaces on a screen inside a moving vehicle. Only use it while parked.

## Changelog

### 1.0.5

- Apps that are slow to build their first screen on a cold start, like YouTube, are no longer given up on after four seconds. After 240 per-frame attempts the transplant keeps checking every 250 ms for up to 30 s while the car scene stays attached, with the app's icon on the car meanwhile (`apptweak/CSMirror.m`).

### 1.0.4

- Auto scale draws apps 1:1 in the car's own points, like a stock CarPlay app. Below 1x the window is larger than the car screen and some video players (IPTV Smarters) stop drawing, so that is a manual choice only now. `CSEffectiveScale` returns 1.0 for Auto (`apptweak/CSSceneBridge.m`), and the preview and footer match (`prefs/CSCarPreview.m`, `CSAppOptionsController.m`).
- Fixed YouTube quitting at launch on iOS 17 by reverting the `-[UIApplication supportsMultipleScenes]` override and extra manifest class lookups from 1.0.3 (`apptweak/CSSceneBridge.m`).
- An app that quits within 20 s of launch twice in a row with the iPad interface falls back to iPhone. The count lives in the app's tmp folder (`carhub-launch.plist`); switching Interface to iPhone and back retries iPad (`apptweak/CSTraits.m`).

### 1.0.3

- The Interface option is back: iPhone (default) or iPad, per app. `idiomMode` is honored again, iPad stores 2 and iPhone removes the key (`shared/CSConfig.m`, `prefs/CSCarPreview.m`).
- Fixed apps opened from the car staying blank. The launch icon window sits on the car scene and was taken for the app's own window; `CSTransplantSourceWindow` now skips it (`apptweak/CSMirror.m`).
- Apps reported multiple-window support while bridged (reverted in 1.0.4).

### 1.0.2

- Orientation and Scale default to **Auto**. Tall is picked only when the app's `UISupportedInterfaceOrientations` lists no landscape, and Auto scale applies when no `scale` key is stored (`apptweak/CSSceneBridge.m`, `shared/CSConfig.m`).
- Apps always use their iPhone interface; the Interface option was removed because CarPlay and iPad idioms broke many layouts.
- Apps whose scene manifest lacks `UIApplicationSupportsMultipleScenes`, like recent YouTube, are treated as single window and moved to the car instead of waiting for a second scene that never comes (`CSAppIsSingleWindowOnly` in `apptweak/CSMirror.m`). This fixed YouTube not opening on iOS 17.
- Haptics no longer vibrate the iPhone while the app is on the car: `UIImpactFeedbackGenerator`, `UISelectionFeedbackGenerator` and `UINotificationFeedbackGenerator` are muted while bridged (`apptweak/CSTraits.m`).

### 1.0.1

- Apps on the car write their log again. With libSandy installed their lines were silently lost; each log path is now opened before it is chosen, so sandboxed apps fall back to their own tmp folder (`shared/CSLog.m`).
- Share Logs adds a one-line summary of each crash report from the last two days: app, time, crash type and reason (`CSAppendCrashSummaries` in `prefs/CSSubpages.m`).
- iOS 16 and 17: newly enabled apps appear on the car right away through the captured `DBIconModel`. Where no live refresh exists, only the CarPlay screen restarts (`CSRestartCarPlaySoon` in `sbtweak/CSCarKitPolicy.m`).

### 1.0.0

The first CarHub release, based on CarSurf 0.2.9-1, shipped as its own package (`com.drahmedhesham.carhub`). Internal identifiers such as the preferences domain and the `carsurf-*` tools are unchanged, so settings carry over and changes stay easy to send upstream.

**Dashboard and app life cycle**

- Enabling or disabling an app refreshes the CarPlay home screen in place, with new icons on the first page. iOS 16 and 17 use `DBDashboardHomeViewController -_handleAppLibraryRefresh`, since `DBApplicationController` only exists from iOS 18 (`sbtweak/CSCarKitPolicy.m`).
- Native CarPlay entitlements are checked with CarHub's own answers suppressed, so a newly enabled app is no longer mistaken for a native CarPlay app and skipped; dashboard work is skipped when only display settings change (`sbtweak/CSCarKitPolicy.m`).
- Phone and car hand-off for transplanted apps, following a recreated phone scene; hand-off cards forward the app's messages to its real root controller (`apptweak/CSMirror.m`).
- The transplant retries every frame, and the car shows the app's icon while the app builds its UI (`apptweak/CSMirror.m`).
- Crash-loop protection: three unstable starts of SpringBoard or CarPlay in a row turn CarHub off before it loads (`sbtweak/CSSystem.m`).

**Display and video**

- Orientation, scale and interface apply live to apps already on the car, with a size transition so the app lays out again (`apptweak/CSSceneBridge.m`, `CSMirror.m`, `CSTraits.m`).
- Fill Screen sets aspect-fill on `AVPlayerLayer` and `AVSampleBufferDisplayLayer` on the car display, and Video Delay shifts the presentation time of frames enqueued on `AVSampleBufferDisplayLayer` (`apptweak/CSVideoFill.m`).

**Power**

- No repeating 5 s timer in SpringBoard and CarPlay; missing-app checks run on change notifications and use `-isInstalled`, so they actually detect uninstalls (`sbtweak/CSCarKitPolicy.m`).
- Apps that are not enabled stop at once, without loading libSandy or listening for changes (`apptweak/CSApp.m`, `shared/CSConfig.m`).
- The standby display link mirrors pause and frame rate and idles at 10 Hz while the car link ticks; its retain cycle is fixed (`apptweak/CSDisplayLink.m`).
- Stack captures and diagnostics only with verbose logging; one open log file, `strftime`, rotation at 2 MB (`shared/CSLog.m`).
- No full app scan at SpringBoard startup; the rewritten scene manifest is cached per app (`sbtweak/CSSystem.m`, `CSSceneManifestSpoof.m`).

**Correctness**

- Prune, pinned dashboard objects and icon-state caches are locked (`shared/CSConfig.m`, `sbtweak/CSCarKitPolicy.m`).
- A missing preferences file means off, and the stale relay is removed (`shared/CSConfigLocation.m`, `CSRelay.m`, `carsurf-helperd.m`).
- Settings re-reads the preferences file when another process changed it, instead of writing back an outdated copy (`prefs/CSPrefsStore.m`).
- `aggressiveEntitlements` is read from CarHub's preferences (`sbtweak/CSEntitlementSpoof.m`).

**Settings and packaging**

- New settings: home banner, app grid, per-app page with live car preview, Fill Screen, per-app Video Delay, presets, Help & Logs with Share Logs (`prefs/`).
- New package that replaces CarSurf; uninstall removes the relay and logs, purge also removes settings (`control`, `layout/DEBIAN/postrm`).

## FAQ

- **Why are there black bars beside videos?** Car displays are much wider than 16:9, so a fitted video leaves bars on both sides. Turn on **Fill Screen with Video** for that app; it trims a little off the top and bottom.
- **The picture is ahead of the sound.** Your car buffers audio longer than it tells iOS. Open the app's page, play a video with someone talking, and raise **Video Delay** until lips and sound match.
- **What is Tall for?** Apps that only work upright look stretched when made wide. Tall gives them a phone-shaped column; Auto picks it for them on its own.
- **CarHub turned itself off.** That is crash-loop protection: SpringBoard or CarPlay restarted several times in a row. Settings explains what happened and offers **Turn Back On**. If it keeps happening, try disabling other SpringBoard tweaks.
- **An app looks too big or too small.** Open it in **Apps** and tap **Reset All Display Settings** so Auto takes over.

## Support

Open **Help & Logs** in Settings, turn on **Verbose Logging**, reproduce the problem, then tap **Share Logs > Email to CarHub Support**.

If you can't reach Settings, turn CarHub off without uninstalling it:

```sh
ssh root@<device> 'touch /var/mobile/Library/Preferences/.carsurf-disable'
```

Switching CarHub back on in Settings removes that file.

## Credits

- [pavunato](https://github.com/pavunato) for CarSurf, which CarHub is built on
- CarBridge, for proving the idea on earlier iOS versions
- [opa334](https://github.com/opa334) for libSandy
