# WhatCable Plasmoid (KDE Plasma 6)

Pure-QML KDE Plasma 6 widget for inspecting USB negotiated data speeds, USB-C E-Marker cable capabilities, and USB-PD charging bottlenecks, powered by [vzaliva/whatcable-linux-cli](https://github.com/vzaliva/whatcable-linux-cli).

All `sysfs` and `libudev` hardware I/O runs asynchronously out-of-process so `plasmashell` never blocks or stutters.

## Highlights

- **Event-Driven Quiet-Window Refresh**: Listens to `usb`, `typec`, `usb_power_delivery`, and `power_supply` udev netlink events (`udev-watch.py`) with zero idle CPU usage, waiting for a configurable quiet window (**default 400 ms**, capped at 2 s) so USB enumeration and USB-PD contract handshakes settle into a single clean update—even while collapsed in the system tray.
- **Self-Explanatory Diagnostics**: Translates raw kernel/USB-IF codes (`sink`/`source`, `dual`, `usb_power_delivery`, PDOs, PPS, XID, `0x0000`) into plain English, distinguishes live charging (`60 W Charging` / `45 W Power In`) from cable ratings (`240 W Cable Max`), marks cable ceilings visually on the power bar, and alerts when a USB 3.x device falls back to USB 2.0 (`480 Mbps`).
- **Progressive Disclosure & Spatial Continuity**: Compact glanceable cards expand smoothly in place into full USB-PD power profiles, E-Marker specs, and on-demand raw `sysfs` attributes while preserving scroll position, keyboard selection, and expansion state across hotplug updates.
- **Keyboard-First & Slash Commands**: Navigate with `↑`/`↓` (`J`/`K`), expand with `Enter` / `←` / `→`, copy specs with `C` / `Ctrl+Shift+C`, or press `/` (`Ctrl+K`) to filter and run `/refresh`, `/issues`, `/expand`, `/collapse`, `/copy`, `/empty`, `/hubs`, `/tree`, `/raw`, `/settings`.

## Requirements

1. **KDE Plasma 6** (with `plasma5support` dataengine module, installed by default on Plasma 6 desktops).
2. **[vzaliva/whatcable-linux-cli](https://github.com/vzaliva/whatcable-linux-cli)** installed in `PATH` (`~/.local/bin/whatcable-linux` or `/usr/local/bin/whatcable-linux`) or configured via the widget's Settings page.

## Install, Preview & Test

### Arch Linux (AUR)

```bash
paru -S whatcable-plasmoid-git
# or use yay:
# yay -S whatcable-plasmoid-git
```

### Manual
```bash
# Run qmllint + udev-watch unit tests + headless QML integration suite + package check
./scripts/test.sh

# Install or upgrade into ~/.local/share/plasma/plasmoids/org.whatcable.plasmoid
./scripts/install.sh

# Preview standalone
plasmawindowed org.whatcable.plasmoid

# Build distributable .plasmoid archive
./scripts/package.sh
```

## License

Licensed under the **GNU General Public License v2.0 or later** (`GPL-2.0-or-later`). See [LICENSE](LICENSE) for full text.
