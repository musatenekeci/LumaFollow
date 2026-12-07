# LumaFollow

**Your external monitor follows your Mac's auto-brightness.**

LumaFollow is a small macOS menu bar app. When your Mac's built-in display gets brighter or dimmer, your external monitor smoothly does the same.

## Why

My M1 iMac adjusts its brightness to the light in the room. The Dell monitor next to it doesn't, so I kept reaching for the buttons under the screen.

The usual fix is DDC/CI, which lets a computer change a monitor's brightness over the video cable. It didn't work here: my USB-C to HDMI adapter shows a perfect picture, but DDC/CI commands get no answer through it. So LumaFollow uses DDC/CI when it works and dims the picture in software when it doesn't.

## Features

- **Follows the built-in display**, including automatic and manual brightness changes
- **Picks the method for you**: hardware brightness over DDC/CI, or software dimming
- **Learns your preference**: move the slider until both screens look the same, and that level is remembered for the current light
- **Light**: about 27 MB of memory and around 0.2% of one CPU core when idle (measured on an M1 iMac)
- **Private**: no network access, no analytics

## Requirements

- A Mac with Apple silicon and a built-in display
- macOS 13 or later
- One external monitor
- Xcode, to build the app

## Install

There is no prebuilt download yet. Build it from source:

```sh
git clone https://github.com/musatenekeci/LumaFollow.git
cd LumaFollow
./build.sh
cp -R build/LumaFollow.app /Applications/
open /Applications/LumaFollow.app
```

## Use

1. Click the sun icon in the menu bar and check which method is in use.
2. With **software dimming**, use the monitor's own buttons to set the highest brightness you want during the day. LumaFollow can only go darker than that.
3. Move the slider until both screens look equally bright.
4. Do it again when the light is very different, such as in the evening. LumaFollow fills in the levels between.

Turn on **Launch at login** in the menu to keep it running. When you quit, software dimming is removed. With DDC/CI, the monitor keeps its last brightness.

## How it works

1. Twice a second, it reads the built-in display's brightness.
2. A curve, shaped by your slider corrections, turns that into a level for the external monitor. A brighter built-in display never makes the monitor darker.
3. The level is sent over DDC/CI, or applied by scaling the monitor's color table (gamma).

| | DDC/CI | Software dimming |
|---|---|---|
| Changes the backlight | Yes | No |
| Can go brighter than the monitor's setting | Yes | No |
| Blacks in a dark room | Darker as the backlight drops | Stay slightly gray |
| Works with any adapter | No | Should |

## Status

This is an early version, tested on one setup: an M1 iMac on macOS 27 with a Dell S2721QSA over a USB-C to HDMI adapter.

- **The DDC/CI mode has not been tested on a real monitor yet**, because mine does not respond to it through my adapter. Reports are very welcome.
- Only one external monitor is supported.
- It relies on private macOS APIs (`DisplayServices`, `IOAVService`), so a macOS update could break it.
- It may conflict with other apps that change the color table, such as f.lux.

## If DDC/CI doesn't work

- Turn on DDC/CI in the monitor's own menu.
- Try a direct USB-C to DisplayPort cable. Some HDMI adapters and hubs don't pass DDC/CI through.

## Contributing

Issues and pull requests are welcome. When you report a display problem, please include your Mac, macOS version, monitor, and the cable or adapter you use.

Run the tests with `swift test`.

## Thanks

[m1ddc](https://github.com/waydabber/m1ddc), [MonitorControl](https://github.com/MonitorControl/MonitorControl) and [Lunar](https://github.com/alin23/Lunar) worked out how to use DDC/CI on Apple silicon. If you want a full-featured display app, try MonitorControl or Lunar.

## License

[MIT](LICENSE)
