![LiquidBars27](docs/images/banner.png)

# LiquidBars27

A rootless tweak that brings the iOS 27 Liquid Glass look to the bars of iOS 18.6: floating glass navigation buttons, floating toolbars and a capsule tab bar.

Made for the iPhone XS Max with Dopamine. **Version 1.0.0 has not been tested on a device yet.**

> [!WARNING]
> This tweak is vibecoded: the code was written with AI (Claude). It builds cleanly, but it has not been run on a device yet, so install it at your own risk and make sure you know how to remove a tweak if apps start crashing.

## Features

- **Tab bar:** a floating glass capsule with a sliding selection highlight, lifted above the bottom safe area
- **Navigation buttons:** a glass circle for Back and glass pills for button groups, with the full-width background replaced by a soft fade that keeps titles readable
- **Toolbars:** bottom toolbars float in the same glass pill
- **Glass finish:** system blur, a rim that is brightest at the top leading edge, continuous corners and a soft shadow, in Light and Dark Mode
- **Touches pass through** the gaps around the pills to the app underneath
- **Left alone:** sheets, popovers, alerts, keyboard accessories, iPad layouts, and bars with an app's own colour or image

![Light and Dark Mode](docs/images/modes.png)

The images here are renders made from the tweak's own geometry, not device screenshots.

## Requirements

- iOS 18 on an arm64e iPhone (A12 or newer)
- A rootless jailbreak such as Dopamine
- ElleKit and PreferenceLoader
- Optional: AltList, for choosing excluded apps from a list

## Install

Download the `.deb` from the [latest release](https://github.com/miniziki/LiquidBars27/releases/latest) and open it in Sileo or Zebra, or install it over SSH:

```sh
sudo dpkg -i com.miniziki.liquidbars27_1.0.0_iphoneos-arm64.deb
sbreload
```

If an app misbehaves, add it under Excluded Apps, or remove the tweak with `sudo dpkg -r com.miniziki.liquidbars27`.

## Settings

Open Settings > LiquidBars27. Close and reopen an app to see changes in it.

| Setting | What it does |
| --- | --- |
| Enabled | Turns the whole tweak on or off |
| Floating Tab Bar | Glass capsule tab bar |
| Floating Navigation Buttons | Glass behind Back and bar buttons |
| Floating Toolbars | Glass pill for bottom toolbars |
| Rim Intensity | How bright the glass edge is, from subtle to pronounced |
| Pill Inset | Space between the tab bar or toolbar and the screen edges, 8 to 32 points |
| Choose Apps | Apps that keep their own bars (needs AltList) |
| Bundle IDs | The same, typed in and separated by commas |
| Respring | Restarts SpringBoard with `sbreload` |

## Build

You need Theos with the iOS 16.5 SDK. On Linux or WSL you also need clang 20 or newer from your distribution, because the clang that ships with Theos produces an older arm64e format that iOS 18 does not load.

```sh
bash build.sh
```

The script checks that every binary has an arm64 slice and a current arm64e slice, then writes the `.deb` to `packages/`.

To check the geometry and redraw the images:

```sh
bash tests/render.sh
```

## How it works

System apps run as arm64e and App Store apps run as arm64, so the package contains both. UIKit lays out each bar first, then the tweak hides the stock background and places glass behind the existing buttons. SpringBoard is skipped.

| File | Purpose |
| --- | --- |
| `Tweak.x` | Hooks for `UITabBar`, `UINavigationBar`, `UIToolbar` and their button views |
| `LBBars.m` | Decides which bars to change, places the glass and filters touches |
| `LBGlassView.m` | The glass capsule and the navigation bar fade |
| `LBGeometry.h` | Sizes, positions and rim brightness, shared with the test |
| `LBSettings.m` | Reads settings, including inside sandboxed apps |
| `prefs/` | The settings page |
| `tests/preview.c` | Checks the geometry and draws the images above |

## Credits

- [iOS18-Runtime-Headers](https://github.com/qingralf/iOS18-Runtime-Headers) for the UIKit class layouts
- [AltList](https://github.com/opa334/AltList) for the app picker

## License

[MIT](LICENSE)
