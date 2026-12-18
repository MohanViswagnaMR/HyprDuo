-- HyprDuo login screen: a minimal Hyprland that only shows the quickshell greeter.
-- greetd runs it as the `greeter` user; when you log in, the greeter quits and this
-- compositor exits so greetd can start your session.

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1.6,
})

hl.env("XCURSOR_THEME", "Sweet-cursors")
hl.env("XCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("XDG_CACHE_HOME", "/tmp/hyprduo-greeter-cache")

hl.config({
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        background_color         = 0x000000,
    },
    input = {
        kb_layout = "us",
        touchpad  = {
            natural_scroll = true,
            tap_to_click   = true,
        },
    },
    general = {
        gaps_in  = 0,
        gaps_out = 0,
        border_size = 0,
    },
})

hl.layer_rule({ match = { namespace = "hyprduo-greeter" }, animation = "fade" })

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c 'qs -p /usr/share/hyprduo-greeter/shell.qml; hyprctl dispatch \"hl.dsp.exit()\"'")
end)
