# The cornice package: the QML shell, the `cornice` command that starts and
# drives it over Quickshell IPC, and `cornice-thumbs` for clipboard image
# previews. Session tools (hyprctl, tailscale, hyprlock, a terminal) are
# expected on the user's PATH; what cornice itself calls is pinned here.
{
  lib,
  symlinkJoin,
  writeShellScriptBin,
  runCommandLocal,
  quickshell,
  bash,
  cliphist,
  coreutils,
  findutils,
  gnugrep,
  imagemagick,
  jq,
  mako,
  networkmanager,
  procps,
  systemd,
  wireplumber,
  wl-clipboard,
  zenity,
}: let
  shell = runCommandLocal "cornice-shell" {} ''
    mkdir -p $out/share/cornice
    cp -r ${../shell} $out/share/cornice/shell
  '';

  thumbs = writeShellScriptBin "cornice-thumbs" ''
    set -euo pipefail
    export PATH="${lib.makeBinPath [cliphist coreutils gnugrep imagemagick]}:$PATH"

    cache="''${XDG_CACHE_HOME:-$HOME/.cache}/cornice/cliphist-thumbs"
    mkdir -p "$cache"
    chmod 700 "$cache"

    snapshot="$(cliphist list 2>/dev/null || true)"
    ids="$(printf '%s\n' "$snapshot" | cut -f1)"

    for f in "$cache"/*.png; do
      [[ -e "$f" ]] || continue
      fid="$(basename "$f" .png)"
      printf '%s\n' "$ids" | grep -qxF "$fid" || rm -f "$f"
    done

    printf '%s\n' "$snapshot" | while IFS= read -r line; do
      case "$line" in
        *"[[ binary data"*png*"]]"|*"[[ binary data"*jpg*"]]"|*"[[ binary data"*jpeg*"]]"|*"[[ binary data"*gif*"]]"|*"[[ binary data"*bmp*"]]"|*"[[ binary data"*webp*"]]")
          id="$(printf '%s' "$line" | cut -f1)"
          [[ -n "$id" ]] || continue
          thumb="$cache/$id.png"
          [[ -s "$thumb" ]] && continue

          raw="$cache/.raw.$id"
          tmp="$thumb.tmp"
          if printf '%s' "$id" | cliphist decode >"$raw" 2>/dev/null; then
            magick "''${raw}[0]" -auto-orient -thumbnail '160x120>' -strip "png:$tmp" 2>/dev/null || true
          fi
          if [[ -s "$tmp" ]]; then
            mv "$tmp" "$thumb"
          else
            rm -f "$tmp"
          fi
          rm -f "$raw"
          ;;
      esac
    done
  '';

  runtimePath = lib.makeBinPath [
    bash
    cliphist
    coreutils
    findutils
    gnugrep
    imagemagick
    jq
    mako
    networkmanager
    procps
    systemd
    thumbs
    wireplumber
    wl-clipboard
    zenity # the notepad's Open and Save as dialogs
  ];

  # Runs the config named "cornice" (~/.config/quickshell/cornice, which the
  # Home Manager module links to this package's shell), so a running bar
  # keeps its identity across upgrades and `cornice restart` finds it.
  cornice = writeShellScriptBin "cornice" ''
    set -euo pipefail

    export PATH="${runtimePath}:$PATH"

    config=cornice
    qs="${quickshell}/bin/qs"
    log_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/quickshell"
    log_file="$log_dir/$config.log"

    active_monitor() {
      hyprctl activeworkspace -j 2>/dev/null \
        | jq -r '.monitor // empty' 2>/dev/null \
        | head -n 1
    }

    fallback_monitor() {
      hyprctl monitors -j 2>/dev/null \
        | jq -r '.[0].name // empty' 2>/dev/null \
        | head -n 1
    }

    monitor_name() {
      local mon
      mon="$(active_monitor || true)"
      if [[ -z "$mon" ]]; then
        mon="$(fallback_monitor || true)"
      fi
      printf '%s\n' "$mon"
    }

    running() {
      "$qs" -c "$config" ipc show >/dev/null 2>&1
    }

    # With the Home Manager module the bar runs as the user unit cornice.service,
    # so a rebuild restarts it; without one it is a daemonized process.
    has_unit() {
      systemctl --user cat cornice.service >/dev/null 2>&1
    }

    start() {
      if running; then
        return
      fi
      if has_unit; then
        systemctl --user start cornice.service
        for _ in $(seq 30); do
          running && break
          sleep 0.1
        done
      else
        mkdir -p "$log_dir"
        "$qs" -c "$config" --no-duplicate --daemonize >"$log_file" 2>&1 || true
        sleep 0.25
      fi
    }

    stop() {
      if has_unit; then
        systemctl --user stop cornice.service
      fi
      "$qs" -c "$config" kill >/dev/null 2>&1 || true
    }

    # The notepad is its own Quickshell process (notepad.qml next to the bar's
    # shell.qml), so a problem in the editor can't take the bar down.
    notepad_entry="''${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/$config/notepad.qml"

    notepad_running() {
      "$qs" -p "$notepad_entry" ipc show 2>/dev/null | grep -q 'target notepad'
    }

    notepad_start() {
      mkdir -p "$log_dir" "''${XDG_DATA_HOME:-$HOME/.local/share}/cornice/notepad/notes"
      if ! notepad_running; then
        "$qs" -p "$notepad_entry" --no-duplicate --daemonize >"$log_dir/$config-notepad.log" 2>&1 || true
        for _ in $(seq 30); do
          notepad_running && break
          sleep 0.1
        done
      fi
    }

    notepad_focused() {
      [[ "$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // empty' 2>/dev/null)" == cornice-notepad ]]
    }

    call() {
      local fn="$1"
      local surface="''${2:-}"
      local mon
      mon="$(monitor_name)"
      start
      if [[ -n "$surface" ]]; then
        "$qs" -c "$config" ipc call bar "$fn" "$mon" "$surface"
      else
        "$qs" -c "$config" ipc call bar "$fn" "$mon"
      fi
    }

    case "''${1:-toggle}" in
      start)
        start
        ;;
      run)
        # The unit's ExecStart: the bar in the foreground. A copy started
        # outside the unit (an older session, a manual start) goes first.
        "$qs" -c "$config" kill >/dev/null 2>&1 || true
        exec "$qs" -c "$config"
        ;;
      stop)
        stop
        ;;
      restart)
        if has_unit; then
          systemctl --user restart cornice.service
        else
          stop
          sleep 0.15
          start
        fi
        ;;
      hide)
        if running; then
          "$qs" -c "$config" ipc call bar hide
        fi
        ;;
      peek | toggle)
        call peek
        ;;
      calendar | media | network | power | clipboard)
        call toggle "$1"
        ;;
      mixer | audio | sound)
        call toggle media
        ;;
      links | connectivity | wifi | bluetooth)
        call toggle network
        ;;
      sidebar)
        call sidebar
        ;;
      dnd | awake)
        start
        "$qs" -c "$config" ipc call bar "$1"
        ;;
      profile)
        start
        "$qs" -c "$config" ipc call bar cycleProfile
        ;;
      size)
        start
        "$qs" -c "$config" ipc call bar size "''${2:-100}"
        ;;
      apps | launcher)
        call toggle launcher
        ;;
      notepad | note | notes)
        notepad_start
        if [[ -n "''${2:-}" ]]; then
          "$qs" -p "$notepad_entry" ipc call notepad open "$(realpath -m -- "$2")"
          hyprctl dispatch focuswindow class:cornice-notepad >/dev/null 2>&1 || true
        elif notepad_focused; then
          "$qs" -p "$notepad_entry" ipc call notepad toggle
        else
          "$qs" -p "$notepad_entry" ipc call notepad present
          hyprctl dispatch focuswindow class:cornice-notepad >/dev/null 2>&1 || true
        fi
        ;;
      status)
        "$qs" -c "$config" list
        ;;
      *)
        cat <<'USAGE'
    usage: cornice [start|stop|restart|run|toggle|hide|calendar|media|audio|network|power|clipboard|sidebar|dnd|awake|profile|size <pct|+|->|apps|notepad [file]|status]
      toggle    show or hide the bar
      hide      close whatever is open (popover, tray menu, sidebar)
      notepad   show the notepad, or hide it when it has focus; with a file, open it in a tab
    USAGE
        exit 2
        ;;
    esac
  '';
in
  symlinkJoin {
    name = "cornice";
    paths = [cornice thumbs shell];
    passthru.shell = "${shell}/share/cornice/shell";
    meta = {
      description = "A Quickshell bar and desktop shell for Hyprland";
      homepage = "https://github.com/berker-z/cornice";
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
      mainProgram = "cornice";
    };
  }
