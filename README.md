# HyprDuo

A personal Hyprland desktop shell for the Asus Zenbook Duo, built on Quickshell.

> **HyprDuo is built on [caelestia-shell](https://github.com/caelestia-dots/shell) by the
> [caelestia-dots](https://github.com/caelestia-dots) team.** Almost everything you see (the bar, drawers,
> dashboard, launcher, notifications, lock screen, settings, the Material You theming and the C++ plugins)
> is their work. HyprDuo adds Zenbook Duo features and personal changes on top. If you like how it looks,
> go star and support the original.

HyprDuo started as a fork of [caelestia-shell](https://github.com/caelestia-dots/shell) 2.6.0
(GPL-3.0) and keeps that licence. Its C++ QML plugins (`HyprDuo.*`) are built from the
pinned upstream source here, so caelestia package updates no longer affect it.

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

- **[caelestia-shell](https://github.com/caelestia-dots/shell)** by [caelestia-dots](https://github.com/caelestia-dots):
  the shell HyprDuo is forked from (v2.6.0), including its QML and C++ plugins. Licensed GPL-3.0, which HyprDuo keeps
  (see `LICENSE`). All upstream design and code credit belongs to them.
- **[caelestia-cli](https://github.com/caelestia-dots/cli)** by caelestia-dots: still used for wallpapers, colour
  schemes, screenshots, recording, clipboard and emoji.
- **[Quickshell](https://quickshell.org)** by [@outfoxxed](https://github.com/outfoxxed):
  the toolkit everything runs on.
- Projects caelestia credits as inspiration: [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland)
  (also the inspiration for HyprDuo's desktop widgets) and [Axenide/Ax-Shell](https://github.com/Axenide/Ax-Shell).
- Bundled: [Google Sans Flex](https://fonts.google.com/specimen/Google+Sans+Flex) (SIL Open Font License,
  `shell/assets/google-sans-flex/LICENSE`) and rgbcx
  by Richard Geldreich (public domain / MIT, `plugin/3rdparty/rgbcx/LICENSE`).
- Icons: [Material Symbols](https://fonts.google.com/icons) by Google (Apache 2.0).

## Licence

GPL-3.0, the same as caelestia-shell. See `LICENSE`.

