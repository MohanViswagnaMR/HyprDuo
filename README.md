# HyprDuo

A personal Hyprland desktop shell for the Asus Zenbook Duo, built on Quickshell.

## What HyprDuo adds

- **Top-bar island**: music strip with live visualiser and swipe to skip, clock and calendar
  events, and quick notices (new song, charging, Bluetooth, Caps Lock)
- **Control Center** (top right): Wi-Fi, Bluetooth, focus, keep-awake, game mode, display, sound and screen recording
- **Command bar** (Super+Space): apps, calculator, conversions and system commands
- **App Library** (tap Super): suggestions, category folders and an A–Z list
- **Dock** that grows out of the screen frame, plus a **workspace overview** with live previews and drag-to-move
- **Desktop widgets**, a **key HUD** (volume, brightness, mic, keyboard light, touchpad)
- **Zenbook Duo support**: Duo Controls app, on-screen key display, per-screen workspace numbering,
  windows that follow when the second screen turns off
- **Login screen** for greetd that matches the shell (`greeter/`)
- Fixes: Bluetooth devices trusted and connected after pairing, Wi-Fi password prompt without KDE

HyprDuo is based on [caelestia-shell](https://github.com/caelestia-dots/shell) v2.6.0 by caelestia-dots,
modified from December 2026 on and released under the same GPL-3.0 licence. Its C++ QML plugins (`HyprDuo.*`)
are built from that source here, so caelestia package updates no longer affect it.

| Path | What |
|---|---|
| `plugin/`, `extras/`, `CMakeLists.txt` | C++ plugins (renamed from `Caelestia.*`) |
| `shell/` | The shell's QML; `~/.config/quickshell/hyprduo` links here. `shell/modules/glass` is the former glass add-on |
| `bin/hyprduo` | The `hyprduo` command (`~/.local/bin/hyprduo` links here) |
| `greeter/` | HyprDuo login screen for greetd (`sudo greeter/install.sh --try`) |
| `upstream/` (not in git) | Untouched caelestia-shell v2.6.0 source, the base for future merges: `git clone --branch v2.6.0 https://github.com/caelestia-dots/shell upstream/caelestia-shell-v2.6.0` |

Build the plugins: `cmake -B build -G Ninja -DCMAKE_INSTALL_PREFIX=$HOME/.local -DVERSION=0.1.0 -DGIT_REVISION=local -DENABLE_MODULES="extras;plugin" -DINSTALL_LIBDIR=lib/hyprduo -DINSTALL_QMLDIR=lib/qt6/qml && cmake --build build && cmake --install build`,
then `hyprduo rebuild` after Qt or library updates.

Still shared with caelestia-cli (kept installed): settings in `~/.config/caelestia`, state
(wallpaper, colour scheme) in `~/.local/state/caelestia`, and the `wallpaper`, `scheme`,
`record`, `screenshot`, `clipboard` and `emoji` commands, which `hyprduo` hands on to `caelestia`.

## Credits

- Based on **[caelestia-shell](https://github.com/caelestia-dots/shell)** by caelestia-dots (GPL-3.0).
  [caelestia-cli](https://github.com/caelestia-dots/cli) is used for wallpapers, colour schemes, screenshots and recording.
- Runs on **[Quickshell](https://quickshell.org)** by [@outfoxxed](https://github.com/outfoxxed).
- Inspiration: [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) (desktop widgets) and
  [Axenide/Ax-Shell](https://github.com/Axenide/Ax-Shell).
- Bundled: Google Sans Flex (SIL Open Font License) and rgbcx by Richard Geldreich (public domain / MIT).
  Icons: Material Symbols by Google (Apache 2.0).

## Licence

GPL-3.0, the same as caelestia-shell. See `LICENSE`.

