# Changelog

Every CarHub release, newest first. Downloads and per-version notes are on the [releases page](https://github.com/DrAhmedHesham/CarHub/releases).

## 1.0.5

- Apps that are slow to build their first screen on a cold start, like YouTube, are no longer given up on after four seconds. After 240 per-frame attempts the transplant keeps checking every 250 ms for up to 30 s while the car scene stays attached, with the app's icon on the car meanwhile (`apptweak/CSMirror.m`).

## 1.0.4

- Auto scale draws apps 1:1 in the car's own points, like a stock CarPlay app. Below 1x the window is larger than the car screen and some video players (IPTV Smarters) stop drawing, so that is a manual choice only now. `CSEffectiveScale` returns 1.0 for Auto (`apptweak/CSSceneBridge.m`), and the preview and footer match (`prefs/CSCarPreview.m`, `CSAppOptionsController.m`).
- Fixed YouTube quitting at launch on iOS 17 by reverting the `-[UIApplication supportsMultipleScenes]` override and extra manifest class lookups from 1.0.3 (`apptweak/CSSceneBridge.m`).
- An app that quits within 20 s of launch twice in a row with the iPad interface falls back to iPhone. The count lives in the app's tmp folder (`carhub-launch.plist`); switching Interface to iPhone and back retries iPad (`apptweak/CSTraits.m`).

## 1.0.3

- The Interface option is back: iPhone (default) or iPad, per app. `idiomMode` is honored again, iPad stores 2 and iPhone removes the key (`shared/CSConfig.m`, `prefs/CSCarPreview.m`).
- Fixed apps opened from the car staying blank. The launch icon window sits on the car scene and was taken for the app's own window; `CSTransplantSourceWindow` now skips it (`apptweak/CSMirror.m`).
- Apps reported multiple-window support while bridged (reverted in 1.0.4).

## 1.0.2

- Orientation and Scale default to **Auto**. Tall is picked only when the app's `UISupportedInterfaceOrientations` lists no landscape, and Auto scale applies when no `scale` key is stored (`apptweak/CSSceneBridge.m`, `shared/CSConfig.m`).
- Apps always use their iPhone interface; the Interface option was removed because CarPlay and iPad idioms broke many layouts.
- Apps whose scene manifest lacks `UIApplicationSupportsMultipleScenes`, like recent YouTube, are treated as single window and moved to the car instead of waiting for a second scene that never comes (`CSAppIsSingleWindowOnly` in `apptweak/CSMirror.m`). This fixed YouTube not opening on iOS 17.
- Haptics no longer vibrate the iPhone while the app is on the car: `UIImpactFeedbackGenerator`, `UISelectionFeedbackGenerator` and `UINotificationFeedbackGenerator` are muted while bridged (`apptweak/CSTraits.m`).

## 1.0.1

- Apps on the car write their log again. With libSandy installed their lines were silently lost; each log path is now opened before it is chosen, so sandboxed apps fall back to their own tmp folder (`shared/CSLog.m`).
- Share Logs adds a one-line summary of each crash report from the last two days: app, time, crash type and reason (`CSAppendCrashSummaries` in `prefs/CSSubpages.m`).
- iOS 16 and 17: newly enabled apps appear on the car right away through the captured `DBIconModel`. Where no live refresh exists, only the CarPlay screen restarts (`CSRestartCarPlaySoon` in `sbtweak/CSCarKitPolicy.m`).

## 1.0.0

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
