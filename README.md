# HyprDuo

A personal Hyprland desktop shell for the Asus Zenbook Duo, built on Quickshell.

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
