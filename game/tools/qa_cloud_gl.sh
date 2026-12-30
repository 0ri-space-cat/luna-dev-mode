#!/usr/bin/env bash
# Real Godot OpenGL render in an isolated Linux QA environment without a
# physical monitor. No system display/session needed. Authenticated temporary
# Xorg dummy display; the server and cookie are removed on exit.
set -euo pipefail
if (( $# < 1 )); then
  echo "Usage: bash game/tools/qa_cloud_gl.sh /absolute/movie.avi [Godot args...]" >&2
  exit 2
fi
output=$(realpath -m "$1"); shift
project=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
display=${LUNA_QA_DISPLAY:-97}
fps=${LUNA_QA_FPS:-30}
size=${LUNA_QA_SIZE:-1280x800}
godot_bin=${GODOT_BIN:-godot}
[[ $display =~ ^[0-9]+$ && $fps =~ ^(30|60)$ && $size =~ ^(1280x800|1024x640)$ ]] || exit 2
for dependency in Xorg xauth xdpyinfo python3 cc "$godot_bin"; do command -v "$dependency" >/dev/null || { echo "Missing: $dependency" >&2; exit 1; }; done
tmp=$(mktemp -d "${TMPDIR:-/tmp}/luna-gl.XXXXXXXX")
xpid=""
cleanup() {
  if [[ -n "$xpid" ]]; then kill "$xpid" 2>/dev/null || true; wait "$xpid" 2>/dev/null || true; fi
  rm -rf -- "$tmp"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
cat > "$tmp/xorg.conf" <<'EOF'
Section "ServerFlags"
    Option "AutoAddDevices" "false"
    Option "AllowMouseOpenFail" "true"
    Option "DontVTSwitch" "true"
EndSection
Section "Device"
    Identifier "Dummy"
    Driver "dummy"
    VideoRam 32768
EndSection
Section "Monitor"
    Identifier "Monitor"
    HorizSync 30-120
    VertRefresh 50-75
    Modeline "1280x800" 83.50 1280 1352 1480 1680 800 803 809 831 -hsync +vsync
EndSection
Section "Screen"
    Identifier "Screen"
    Device "Dummy"
    Monitor "Monitor"
    DefaultDepth 24
    SubSection "Display"
        Depth 24
        Modes "1280x800"
        Virtual 1280 800
    EndSubSection
EndSection
Section "ServerLayout"
    Identifier "Layout"
    Screen "Screen"
EndSection
EOF
touch "$tmp/Xauthority"
chmod 600 "$tmp/Xauthority"
cookie=$(python3 -c 'import secrets; print(secrets.token_hex(16))')
xauth -f "$tmp/Xauthority" add "127.0.0.1:$display" MIT-MAGIC-COOKIE-1 "$cookie"
unset cookie
export DISPLAY="127.0.0.1:$display" XAUTHORITY="$tmp/Xauthority"
# TCP is needed on some isolated cloud hosts; constrain BOTH IPv4 and
# IPv6 sockets to loopback, plus the private cookie. Never use -ac.
cc -shared -fPIC "$project/tools/qa_cloud_loopback.c" -o "$tmp/loopback.so" -ldl
xorg_bin=$(command -v Xorg)
[[ -x /usr/lib/xorg/Xorg ]] && xorg_bin=/usr/lib/xorg/Xorg
LD_PRELOAD="$tmp/loopback.so" "$xorg_bin" ":$display" -config "$tmp/xorg.conf" -noreset -nolisten local -nolisten unix -listen tcp -auth "$XAUTHORITY" -logfile "$tmp/Xorg.log" -novtswitch >"$tmp/Xorg.stdout" 2>&1 &
xpid=$!
ready=false
for attempt in {1..20}; do
  if ! kill -0 "$xpid" 2>/dev/null; then cat "$tmp/Xorg.stdout" >&2; exit 1; fi
  if xdpyinfo >/dev/null 2>&1; then ready=true; break; fi
  sleep .25
done
if [[ $ready != true ]]; then cat "$tmp/Xorg.stdout" >&2; exit 1; fi
mkdir -p "$(dirname "$output")" "$tmp/data" "$tmp/config" "$tmp/cache"
export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
export LUNA_MODULE_FPS="$fps" LUNA_MODULE_VIEWPORT="${size%x*}"
if [[ ! -d "$project/.godot/imported" ]]; then
  "$godot_bin" --headless --path "$project" --editor --import
fi
# Screenshot probes use actual native frame capture, rather than producing a
# redundant movie, while preserving the original default movie workflow.
if [[ ${LUNA_QA_CAPTURE_ONLY:-0} == 1 ]]; then
  "$godot_bin" --display-driver x11 --rendering-method gl_compatibility --audio-driver Dummy --path "$project" --resolution "$size" --fixed-fps "$fps" "$@"
else
  "$godot_bin" --display-driver x11 --rendering-method gl_compatibility --audio-driver Dummy --path "$project" --resolution "$size" --fixed-fps "$fps" --write-movie "$output" "$@"
fi
