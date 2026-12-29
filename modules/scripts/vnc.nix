{ pkgs, hostMonitors, ... }:
{
  home.packages = [
    (pkgs.writeShellScriptBin "vnc" ''
      #!/usr/bin/env bash

      WAYVNC="${pkgs.wayvnc}/bin/wayvnc"
      TAILSCALE="${pkgs.tailscale}/bin/tailscale"
      PRIMARY="${hostMonitors.primary}"

      DISPLAY_MODE=virtual
      RESOLUTION=1280x720@30
      POSITION=auto-center-up
      SCALE=1
      ADDRESS=tailscale
      DETACH=0

      XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
      STATE="$XDG_RUNTIME_DIR/vnc.state"
      LOG="$XDG_RUNTIME_DIR/vnc.log"

      usage() {
        cat <<'EOF'
      Usage: vnc [options]
             vnc stop

      Options:
        --display virtual|primary      Create a virtual display (default) or use the primary monitor
        --resolution MODE              1280x720@30 (default) | 1920x1080@60
        --position POS                 auto-center-up (default) | auto-center-down | auto-left | auto-right
        --scale N                      Scale factor (default: 1)
        --address tailscale|localhost  Bind address (default: tailscale)
        -d, --detach                   Keep running in the background (for SSH); stop with 'vnc stop'
        -h, --help                     Show this help

      Resolution, position and scale only apply to the virtual display.
      Without --detach, type q or quit to stop wayvnc and remove the virtual display.
      EOF
      }

      setup_session() {
        [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ] && [ -n "$WAYLAND_DISPLAY" ] && return 0
        local dir pid display
        for dir in "$XDG_RUNTIME_DIR"/hypr/*/; do
          { read -r pid; read -r display; } < "$dir/hyprland.lock" 2>/dev/null || continue
          if kill -0 "$pid" 2>/dev/null; then
            export HYPRLAND_INSTANCE_SIGNATURE="$(basename "$dir")"
            export WAYLAND_DISPLAY="$display"
            return 0
          fi
        done
        return 1
      }

      wayvnc_alive() {
        [ -n "$1" ] && grep -qa wayvnc "/proc/$1/cmdline" 2>/dev/null
      }

      stop_vnc() {
        if [ ! -f "$STATE" ]; then
          echo "VNC is not running"
          return 0
        fi
        local mode output pid
        { read -r mode; read -r output; read -r pid; } < "$STATE"
        if wayvnc_alive "$pid"; then
          kill "$pid" 2>/dev/null || true
          for _ in 1 2 3 4 5 6 7 8 9 10; do
            kill -0 "$pid" 2>/dev/null || break
            sleep 0.1
          done
          kill -9 "$pid" 2>/dev/null || true
        fi
        if [ "$mode" = virtual ] && setup_session; then
          hyprctl output remove "$output" 2>/dev/null || true
        fi
        rm -f "$STATE"
        echo "VNC stopped"
      }

      if [ "$1" = stop ]; then
        stop_vnc
        exit 0
      fi

      while [ $# -gt 0 ]; do
        case "$1" in
          -h|--help) usage; exit 0 ;;
          -d|--detach) DETACH=1; shift ;;
          --display|--resolution|--position|--scale|--address)
            [ $# -ge 2 ] || { echo "Missing value for $1"; exit 1; }
            case "$1" in
              --display) DISPLAY_MODE="$2" ;;
              --resolution) RESOLUTION="$2" ;;
              --position) POSITION="$2" ;;
              --scale) SCALE="$2" ;;
              --address) ADDRESS="$2" ;;
            esac
            shift 2
            ;;
          *) echo "Unknown option: $1"; usage; exit 1 ;;
        esac
      done

      case "$DISPLAY_MODE" in
        virtual|primary) ;;
        *) echo "Invalid --display: $DISPLAY_MODE"; exit 1 ;;
      esac
      case "$RESOLUTION" in
        1280x720@30|1920x1080@60) ;;
        *) echo "Invalid --resolution: $RESOLUTION"; exit 1 ;;
      esac
      case "$POSITION" in
        auto-center-up|auto-center-down|auto-left|auto-right) ;;
        *) echo "Invalid --position: $POSITION"; exit 1 ;;
      esac
      case "$SCALE" in
        ""|*[!0-9.]*) echo "Invalid --scale: $SCALE"; exit 1 ;;
      esac
      case "$ADDRESS" in
        tailscale|localhost) ;;
        *) echo "Invalid --address: $ADDRESS"; exit 1 ;;
      esac

      if [ -f "$STATE" ]; then
        stale_pid=$(sed -n 3p "$STATE")
        if wayvnc_alive "$stale_pid"; then
          echo "VNC already running (pid $stale_pid). Use 'vnc stop' first."
          exit 1
        fi
        rm -f "$STATE"
      fi

      if ! setup_session; then
        echo "No running Hyprland session found"
        exit 1
      fi

      OUTPUT=""
      WAYVNC_PID=""

      cleanup() {
        if [ -n "$WAYVNC_PID" ]; then
          kill "$WAYVNC_PID" 2>/dev/null || true
          wait "$WAYVNC_PID" 2>/dev/null || true
        fi
        if [ -n "$OUTPUT" ] && [ "$DISPLAY_MODE" = virtual ]; then
          hyprctl output remove "$OUTPUT" 2>/dev/null || true
        fi
      }
      trap cleanup EXIT
      trap 'exit 0' INT TERM HUP

      if [ "$DISPLAY_MODE" = virtual ]; then
        OUTPUT=vnc0
        # Remove a leftover virtual display from a previous crashed run.
        hyprctl output remove "$OUTPUT" 2>/dev/null || true
        hyprctl output create headless "$OUTPUT"
        hyprctl eval "hl.monitor({ output = \"$OUTPUT\", mode = \"$RESOLUTION\", position = \"$POSITION\", scale = $SCALE })"
      else
        OUTPUT="$PRIMARY"
      fi

      case "$ADDRESS" in
        tailscale)
          ADDRESS_VALUE="$("$TAILSCALE" ip -4 | head -n 1)"
          if [ -z "$ADDRESS_VALUE" ]; then
            echo "No tailscale IPv4 address available"
            exit 1
          fi
          ;;
        localhost) ADDRESS_VALUE=127.0.0.1 ;;
      esac

      if [ "$DETACH" = 1 ]; then
        nohup "$WAYVNC" -o "$OUTPUT" "$ADDRESS_VALUE" >"$LOG" 2>&1 </dev/null &
        WAYVNC_PID=$!
        trap - EXIT INT TERM HUP
        printf '%s\n%s\n%s\n' "$DISPLAY_MODE" "$OUTPUT" "$WAYVNC_PID" > "$STATE"
        echo "VNC on $ADDRESS_VALUE:5900 (output $OUTPUT). Stop with: vnc stop"
        echo "Log: $LOG"
        exit 0
      fi

      "$WAYVNC" -o "$OUTPUT" "$ADDRESS_VALUE" &
      WAYVNC_PID=$!

      echo "VNC on $ADDRESS_VALUE:5900 (output $OUTPUT). Type q or quit to stop."

      if [ -t 0 ]; then
        while IFS= read -r line; do
          case "$line" in
            q|quit) break ;;
          esac
        done
      else
        wait "$WAYVNC_PID"
      fi
    '')
  ];
}
