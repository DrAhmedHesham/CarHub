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

**Customize.** A live preview of your car screen with Orientation and Scale (Auto by default), Fill Screen with Video, the app's own Video Delay, Presets, Reset and Remove from CarPlay.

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

- Apps that take a while to build their first screen on a cold start (YouTube) are no longer given up on after four seconds; CarHub keeps the launch icon up and waits up to 30 more seconds.

<details>
<summary><b>Technical details</b></summary>

| Area | Change |
|---|---|
| `apptweak/CSMirror.m` | After the 240 per-frame attempts (about 4 s), the transplant keeps polling every 250 ms for up to 30 s while the car scene stays attached; the launch placeholder stays up meanwhile. |

</details>

### 1.0.4

- Auto scale now draws apps 1:1 in the car's own points, like a stock CarPlay app. Shrinking below 1x made some video players (Smarters) stop playing; it is now a manual choice only.
- Fixed YouTube quitting at launch, caused by a multi-window change in 1.0.3 that is now reverted.
- If an app keeps quitting right after launch with the iPad interface, it falls back to the iPhone interface on its own.

<details>
<summary><b>Technical details</b></summary>

| Area | Change |
|---|---|
| `apptweak/CSSceneBridge.m` | `CSEffectiveScale` returns 1.0 for Auto; the 320-point canvas fit is gone. |
| `apptweak/CSSceneBridge.m` | Reverted the `-[UIApplication supportsMultipleScenes]` override and the extra manifest class lookups from 1.0.3. |
| `apptweak/CSTraits.m` | Launch counter in the app's tmp folder (`carhub-launch.plist`). Two launches in a row that end within 20 s with iPad set `padBlocked`, which forces the Phone idiom until Interface is set to iPhone. |
| `prefs/CSCarPreview.m`, `CSAppOptionsController.m` | Preview uses 1.0 for Auto; the footer explains scales below 1x. |

</details>

### 1.0.3

- The Interface option is back: iPhone (default) or iPad, per app.
- Fixed apps opened from the car staying blank: the launch icon shown while an app starts was mistaken for the app's own window.
- Apps that support more than one window report it while CarHub is bridging them (reverted in 1.0.4).

<details>
<summary><b>Technical details</b></summary>

| Area | Change |
|---|---|
| `apptweak/CSMirror.m` | `CSTransplantSourceWindow` skips the launch placeholder window, which sits on the car scene and was being taken for the app's own window. |
| `shared/CSConfig.m`, `prefs/CSCarPreview.m` | `idiomMode` honored again (iPad stores 2, iPhone removes the key); Interface segment back in the preview cell. |
| `apptweak/CSSceneBridge.m` | Overrode `-[UIApplication supportsMultipleScenes]` while bridging (reverted in 1.0.4). |

</details>

### 1.0.2

- Adapts to every car: Orientation and Scale default to **Auto**. Auto picks Wide for apps that rotate and Tall for portrait-only apps, and fits the scale to the car screen's real height.
- Apps are always shown with their iPhone interface; the Interface option is gone (CarPlay and iPad interfaces broke many layouts).
- Apps that use scenes but only one window, like recent YouTube versions, are moved to the car instead of waiting for a second window that never comes. This fixes YouTube not opening on iOS 17.
- An app's haptic feedback no longer vibrates the iPhone while the app is on the car.

<details>
<summary><b>Technical details</b></summary>

| Area | Change |
|---|---|
| `apptweak/CSSceneBridge.m` | Auto orientation: Tall only when the app's `UISupportedInterfaceOrientations` lists no landscape. Auto scale when no `scale` key is stored (`scaleIsAuto`). |
| `apptweak/CSMirror.m` | `CSAppIsSingleWindowOnly` treats a manifest without `UIApplicationSupportsMultipleScenes` as single window, so such apps use transplant mode. |
| `apptweak/CSTraits.m` | `UIImpactFeedbackGenerator`, `UISelectionFeedbackGenerator` and `UINotificationFeedbackGenerator` are muted while the app is bridged to the car. |
| `shared/CSConfig.m` | Layout defaults to Auto; the idiom is always Phone. |

</details>

### 1.0.1

- Apps that are on the car write their log again. With libSandy installed their log lines were silently lost, which hid what went wrong inside them.
- Share Logs adds a one-line summary of each crash from the last two days (app, time, crash type and reason).
- iOS 17: newly enabled apps appear on the car right away. If a release offers no live refresh, CarHub briefly restarts only the CarPlay screen instead of waiting for the next reconnect.

<details>
<summary><b>Technical details</b></summary>

| Area | Change |
|---|---|
| `shared/CSLog.m` | Each candidate log path is opened before it is chosen, so sandboxed apps fall back to their own tmp folder instead of dropping lines. |
| `prefs/CSSubpages.m` | `CSAppendCrashSummaries` reads the header of each `.ips` report from the last two days. |
| `sbtweak/CSCarKitPolicy.m` | iOS 16/17 live refresh through the captured `DBIconModel`; `CSRestartCarPlaySoon` when no refresh path exists. |

</details>

### 1.0.0

The first CarHub release, based on CarSurf 0.2.9-1, shipped as its own package (`com.drahmedhesham.carhub`). Internal identifiers such as the preferences domain and the `carsurf-*` tools are unchanged, so settings carry over and changes stay easy to send upstream.

<details>
<summary><b>Technical details</b></summary>

#### Dashboard and app life cycle

| Area | Change |
|---|---|
| `sbtweak/CSCarKitPolicy.m` | iOS 16/17: enabling or disabling an app refreshes the CarPlay home screen through `DBDashboardHomeViewController -_handleAppLibraryRefresh` (there is no `DBApplicationController` before iOS 18). New icons go on the first page. |
| `sbtweak/CSCarKitPolicy.m` | Native CarPlay entitlements are checked with CarHub's own answers suppressed, so a newly enabled app is no longer mistaken for a native CarPlay app and skipped. |
| `sbtweak/CSCarKitPolicy.m` | Dashboard work is skipped entirely when only display settings change. |
| `apptweak/CSMirror.m` | Phone and car hand-off for transplanted apps, following a recreated phone scene; hand-off cards forward the app's own messages to its real root controller. |
| `apptweak/CSMirror.m` | The transplant retries every frame, and the car shows the app's icon while the app builds its UI. |
| `sbtweak/CSSystem.m` | Crash-loop protection: three unstable starts of SpringBoard or CarPlay in a row turn CarHub off before it loads. |

#### Display and video

| Area | Change |
|---|---|
| `apptweak/CSSceneBridge.m`, `CSMirror.m`, `CSTraits.m` | Orientation, scale and interface apply live to apps already on the car, with a size transition so the app lays out again. |
| `apptweak/CSVideoFill.m` | Fill Screen sets aspect-fill on `AVPlayerLayer` and `AVSampleBufferDisplayLayer` on the car display. |
| `apptweak/CSVideoFill.m` | Video Delay shifts the presentation time of frames enqueued on `AVSampleBufferDisplayLayer`. |

#### Power

| Area | Change |
|---|---|
| `sbtweak/CSCarKitPolicy.m` | Removed a repeating 5 s timer in SpringBoard and CarPlay; missing-app checks run on change notifications, and use `-isInstalled` so they actually detect uninstalls. |
| `apptweak/CSApp.m`, `shared/CSConfig.m` | Apps that are not enabled stop at once, without loading libSandy or listening for changes. |
| `apptweak/CSDisplayLink.m` | The standby display link mirrors pause and frame rate and idles at 10 Hz while the car link ticks; its retain cycle is fixed. |
| `shared/CSLog.m`, `sbtweak/*` | Stack captures and diagnostics only with verbose logging; one open log file, `strftime`, rotation at 2 MB. |
| `sbtweak/CSSystem.m`, `CSSceneManifestSpoof.m` | No full app scan at SpringBoard startup; the rewritten scene manifest is cached per app. |

#### Correctness

| Area | Change |
|---|---|
| `shared/CSConfig.m`, `sbtweak/CSCarKitPolicy.m` | Prune, pinned dashboard objects and icon-state caches are locked. |
| `shared/CSConfigLocation.m`, `CSRelay.m`, `carsurf-helperd.m` | A missing preferences file means off, and the stale relay is removed. |
| `prefs/CSPrefsStore.m` | Settings re-reads the preferences file when another process changed it instead of writing back an outdated copy. |
| `sbtweak/CSEntitlementSpoof.m` | `aggressiveEntitlements` is read from CarHub's preferences. |

#### Settings and packaging

| Area | Change |
|---|---|
| `prefs/` | New settings: home banner, app grid, per-app page with live car preview, scale reset, Fill Screen, per-app Video Delay, presets, Help & Logs with Share Logs. |
| `control`, `layout/DEBIAN/postrm` | New package that replaces CarSurf; uninstall removes the relay and logs, purge also removes settings. |

</details>

## FAQ

<details>
<summary><b>Why are there black bars beside videos?</b></summary>

Car displays are much wider than 16:9 (often around 2.7:1), so a fitted video leaves bars on both sides. Turn on **Fill Screen with Video** for that app to cover the whole display; it trims a little off the top and bottom.
</details>

<details>
<summary><b>The picture is ahead of the sound.</b></summary>

Your car buffers audio longer than it tells iOS. Tap the app in **Apps**, play a video with someone talking, and raise **Video Delay** until lips and sound match. It works with YouTube and most streaming players.
</details>

<details>
<summary><b>What is Tall for?</b></summary>

Some apps only work upright and look stretched when made wide. Tall gives them a phone-shaped column. For nearly everything else, use Wide.
</details>

<details>
<summary><b>CarHub turned itself off.</b></summary>

That is crash-loop protection: SpringBoard or CarPlay restarted several times in a row, so CarHub stepped aside. Settings explains what happened and offers **Turn Back On**. If it keeps happening, try disabling other tweaks that load into SpringBoard.
</details>

<details>
<summary><b>How do I report a problem?</b></summary>

Open **Help & Logs**, turn on **Verbose Logging**, reproduce the problem, then tap **Share Logs** and choose **Email to CarHub Support**. It sends one file with everything needed to look into it.
</details>

<details>
<summary><b>Something went wrong and I can't reach Settings.</b></summary>

Turn CarHub off without uninstalling it:

```sh
ssh root@<device> 'touch /var/mobile/Library/Preferences/.carsurf-disable'
```

Switching CarHub back on in Settings removes that file.
</details>

## Credits

- [pavunato](https://github.com/pavunato) for CarSurf, which CarHub is built on
- CarBridge, for proving the idea on earlier iOS versions
- [opa334](https://github.com/opa334) for libSandy
