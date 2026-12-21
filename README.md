# cornice

A bar and desktop shell for [Hyprland](https://hypr.land), written in QML on [Quickshell](https://quickshell.org). One long-running process draws the bar, its popovers, a control centre and a launcher, and reads the system straight from PipeWire, MPRIS, UPower, BlueZ, NetworkManager and Hyprland's IPC instead of polling scripts.

Status: my daily shell on a laptop and a desktop. Nobody else has used it yet, so expect rough edges outside that setup.

## What it does

**Bar.** Workspaces, a media island (volume slider, play state, artist and title; click to play or pause, scroll to skip), clock and date with the focused window's title, status toggles, network, volume, battery, power profile, system tray, clipboard, control centre and power menu. Everything is built from one set of components, so every island, popover and row looks the same.

**Popovers.**
- Calendar.
- Media: now playing, an output picker (any PipeWire sink, plus paired Bluetooth headphones: one click connects them and switches the output over), and output and input sliders.
- Network: Wi-Fi networks with inline password entry, Bluetooth devices with visible Connect / Disconnect / Pair buttons, and Tailscale exit nodes, discovered from `tailscale status` and picked from a list.
- Clipboard history with image thumbnails.
- Power: lock, log out, suspend, reboot, shut down.

**Control centre.** A toggle grid (Wi-Fi, Bluetooth, exit node, do not disturb, keep awake, microphone), sliders, now playing, notifications, theme, and a per-machine size control.

**Launcher.** Fuzzy search over applications, open windows and cornice's own commands, plus a calculator (`= 23*19`). Frequently used apps rank higher over time. Enter on an app that is already running switches to its window; Ctrl+Enter starts another. Bound to a Hyprland global shortcut, so it draws in about one frame.

**Notepad.** A plain-text editor in the same look, for the jobs Notepad does on Windows. Tabs; scratch notes that save themselves as you type and come back after a restart, with Ctrl+Shift+T to reopen a closed one; real files opened with Ctrl+O or `cornice notepad <file>` and saved with Ctrl+S (a dot on the tab marks unsaved changes); find and replace (Ctrl+F, Ctrl+H), go to line (Ctrl+G), any installed font, Ctrl +/− for size, word wrap (Alt+Z). No Markdown or syntax colours, on purpose. It floats centred over your windows; Esc hides it (after closing the find bar or any open picker first), and it hides rather than quits, so it opens instantly. It runs as its own process, so it can't take the bar down. Notes and the session live in `$XDG_DATA_HOME/cornice/notepad/`.

**Themes.** Nord, Gruvbox Dark, Tokyo Night, Catppuccin Mocha, Dracula, One Dark, Solarized Dark, Everforest Dark, Rosé Pine and Kanagawa Wave, switched live. The choice and the UI size are remembered per machine in `$XDG_STATE_HOME/cornice/`.

**Laptop bits.** Battery, and power profiles through power-profiles-daemon: the bar item, the launcher and any key bound to `cornice profile` all cycle the same Quiet → Balanced → Turbo.

## Requirements

Hyprland and Quickshell. The notepad's Open and Save as dialogs use zenity (the Nix package brings it). Optional, each enabling its own part: NetworkManager (Wi-Fi), BlueZ (Bluetooth), mako (notifications and do not disturb), cliphist (clipboard), power-profiles-daemon (profiles), UPower (battery), Tailscale (exit nodes), and Spotify (the media island follows Spotify only).

## Installing with Nix

cornice is a flake with a package and a Home Manager module.

```nix
# flake.nix
inputs.cornice.url = "github:berker-z/cornice";

# Home Manager
imports = [ inputs.cornice.homeManagerModules.default ];
programs.cornice.enable = true;
```

The module installs the `cornice` command, links the shell as the Quickshell config named `cornice`, runs the bar as the user unit `cornice.service` with the graphical session, and appends a Hyprland fragment that binds its surfaces to Super+Alt+letter. Because the bar is a unit, Home Manager restarts it when a switch brings a new version, so an update shows up without logging out. Set `programs.cornice.systemd.enable = false` to start it from Hyprland instead, and `programs.cornice.systemd.target` to tie it to a target other than `wayland.systemd.target`. The fragment is written for Hyprland's Lua config. With a hyprlang config, set `programs.cornice.hyprland.enable = false` and bind the commands below yourself.

For the launcher, bind a key to the global shortcut rather than to the command, which costs a few hundred milliseconds of process start-up:

```lua
hl.bind("SUPER + R", hl.dsp.global("cornice:launcher"))
```

## The `cornice` command

```
cornice start | stop | restart
cornice toggle                 show or hide the bar
cornice hide                   close whatever is open
cornice calendar | media | network | power | clipboard | sidebar | launcher
cornice dnd | awake            toggle do not disturb / keep awake
cornice profile                cycle the power profile
cornice size 110 | + | -       UI size in percent, or a 5% step
cornice notepad [file]         show the notepad (hide it if focused), or open a file in it
```

## Working on it

Run the shell straight from a checkout. Quickshell reloads it on every save:

```sh
cornice stop
qs -p ./shell
```

Editing files under a running instance occasionally crashes Quickshell's live reload; restarting it is enough.

## License

MIT
