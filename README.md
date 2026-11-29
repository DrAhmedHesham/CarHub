<p align="center">
  <img src="assets/icon.png" width="132" alt="CarHub icon">
</p>

<h1 align="center">CarHub</h1>

<p align="center"><b>Every app, on CarPlay.</b></p>

<p align="center">
  <img src="https://img.shields.io/badge/version-1.0.5-30d158?style=flat-square" alt="version 1.0.5">
  <img src="https://img.shields.io/badge/iOS-15%E2%80%9318-111111?style=flat-square&logo=apple&logoColor=white" alt="iOS 15 to 18">
  <img src="https://img.shields.io/badge/jailbreak-rootless-0a84ff?style=flat-square" alt="rootless">
  <img src="https://img.shields.io/badge/tested-iOS%2016.5%20%C2%B7%2017.2-30d158?style=flat-square" alt="tested on iOS 16.5 and 17.2">
  <img src="https://img.shields.io/badge/built%20with-Theos-e07b39?style=flat-square" alt="built with Theos">
</p>

<p align="center">
  Put any app on your car's display with its full interface, touch and all.<br>
  Turn it on, pick your apps, drive.<br>
  Works on iOS 15 to 18 with a rootless jailbreak.
</p>

<p align="center">
  <img src="assets/screenshots/home.png" width="31%" alt="CarHub home in Settings">&nbsp;
  <img src="assets/screenshots/apps.png" width="31%" alt="Choosing apps for the car">&nbsp;
  <img src="assets/screenshots/app.png" width="31%" alt="An app's car display settings">
</p>

<p align="center">
  <a href="#highlights">Highlights</a> ·
  <a href="#install">Install</a> ·
  <a href="#known-issues">Known issues</a> ·
  <a href="#whats-new">What's new</a> ·
  <a href="#tips">Tips</a>
</p>

---

## Highlights

- **Any app on your car.** Pick apps in Settings and they show up on the CarPlay home screen with their full interface. Touch, typing, video and menus all work.
- **Instant.** Icons appear or disappear on the car the moment you switch them, with no respring or reconnect.
- **Fits every car.** Orientation and scale adjust to your car's screen and to each app. You can still pick Wide or Tall, iPhone or iPad, or your own scale, and watch the change on a live preview.
- **Made for video.** Fill Screen removes the black bars, and Video Delay fixes cars that play sound behind the picture.
- **Phone and car hand-off.** Open the app on your iPhone and it moves there. Leave it and it goes back to the car.
- **Simple settings.** Your car apps sit at the top of an icon grid. Tap one to customize it, or tap any other app to add it.
- **Stable and light.** Nothing runs in apps you have not picked, there are no background timers, and CarHub turns itself off if CarPlay keeps crashing.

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

## What's new

**1.0.5:** YouTube and other apps that take a while to build their first screen no longer get stuck on the app icon.

Older versions are in the [changelog](CHANGELOG.md) and on the [releases page](https://github.com/DrAhmedHesham/CarHub/releases).

## Tips

- Car screens are wider than 16:9, so videos get black bars on the sides. Turn on Fill Screen with Video for that app to get rid of them.
- If the picture runs ahead of the sound, play something with people talking and raise Video Delay until it lines up.
- Tall is for apps that only work upright. Auto already picks it for those, so you rarely need to set it.
- If an app looks too big or too small, open it in Apps and tap Reset All Display Settings.
- If CarHub switches itself off, SpringBoard or CarPlay kept restarting. Turn it back on in Settings, and if it happens again try without your other SpringBoard tweaks.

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
