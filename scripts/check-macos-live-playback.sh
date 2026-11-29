#!/usr/bin/env bash
# Runs on a fresh Apple-silicon runner, using the installed production plugin.
set -euo pipefail
umask 077
config="$HOME/Library/Application Support/obs-studio"
if [[ -e "$config/user.ini" || -e "$config/global.ini" || -d "$config/basic" ]]; then
  echo "Run this test on a clean account with no saved OBS configuration." >&2
  exit 1
fi
work=$(mktemp -d)
profile="$config/basic/profiles/Playback"
socket_config="$config/plugin_config/obs-websocket/config.json"
test ! -e "$socket_config"
obs_pid=
cleanup() {
  local status=$?
  if (( status != 0 )) && [[ -f "$work/obs.log" ]]; then
    # Published diagnostics contain neither signaling payloads nor the WebSocket password.
    grep -Eih 'error|failed|initializ|graphics|Loading module:|VDO.Ninja plugin loaded' "$work/obs.log" "$work/obs.err" |
      grep -Eiv 'password|candidate:|wss?://|https?://|signaling' | tail -n 45 || true
    if [[ ${testing_stock:-false} == true ]]; then
      tail -n 30 "$work/obs.log" | grep -Eiv 'password|wss?://|https?://' || true
    fi
    python3 - "$HOME/Library/Logs/DiagnosticReports" /Library/Logs/DiagnosticReports <<'PY'
import json, pathlib, sys, time
for _ in range(12):
    files = [f for directory in sys.argv[1:] for f in pathlib.Path(directory).glob('*.[iI][pP][sS]')
             if f.name.lower().startswith('obs') and time.time() - f.stat().st_mtime < 300]
    if files:
        break
    time.sleep(1)
if files:
    with max(files, key=lambda f: f.stat().st_mtime).open() as report:
        report.readline()
        crash = json.load(report)
    print("OBS crash", crash.get('exception', {}).get('type'), crash.get('termination', {}).get('indicator'))
    images = crash.get('usedImages', [])
    for thread in crash.get('threads', []):
        if thread.get('triggered'):
            for frame in thread.get('frames', [])[:18]:
                index = frame.get('imageIndex', -1)
                name = images[index].get('name') if 0 <= index < len(images) else '?'
                print(name, frame.get('symbol', ''))
PY
  fi
  if [[ -n "$obs_pid" ]]; then kill -TERM "$obs_pid" 2>/dev/null || true; fi
  rm -f "$socket_config"
  rm -rf "$work"
}
trap cleanup EXIT
mkdir -p "$profile" "$config/basic/scenes" "$(dirname "$socket_config")"
export OBS_WEBSOCKET_PASSWORD
OBS_WEBSOCKET_PASSWORD=$(openssl rand -hex 24)
printf '{"server_enabled":true,"server_port":4455,"auth_required":true,"server_password":"%s","first_load":false}' \
  "$OBS_WEBSOCKET_PASSWORD" > "$socket_config"
IFS=. read -r major minor patch <<< "${OBS_VERSION:?Specify the OBS runtime under test}"
printf '[General]\nMacOSPermissionsDialogLastShown=100\nLastVersion=%d\n' \
  "$((major << 24 | minor << 16 | patch))" > "$config/global.ini"
printf '[General]\nFirstRun=true\n[Basic]\nProfile=Playback\nProfileDir=Playback\n' > "$config/user.ini"
case ${PLAYBACK_FPS:?Specify the target frame rate} in 15|30) ;; *) exit 1 ;; esac
cat > "$profile/basic.ini" <<INI
[General]
Name=Playback
[Output]
Mode=Simple
[SimpleOutput]
StreamEncoder=x264
StreamAudioEncoder=aac
[Video]
BaseCX=640
BaseCY=360
OutputCX=640
OutputCY=360
FPSType=2
FPSNum=$PLAYBACK_FPS
FPSDen=1
INI

# Keep the top row constant for pixel checks and the moving test pattern below it.
colors=(18b428 be2d2d 2d46be b4a01e 28aab4 a52da0 202020 d2d2d2)
pattern="testsrc2=size=640x360:rate=$PLAYBACK_FPS,format=rgb24"
for i in "${!colors[@]}"; do
  pattern+=",drawbox=x=$((i*80)):y=0:w=80:h=100:color=0x${colors[$i]}:t=fill"
done
ffmpeg -v error -f lavfi -i "$pattern" -f lavfi -i sine=frequency=440:sample_rate=48000 \
  -t 4 -c:v ffv1 -pix_fmt bgr0 -c:a pcm_s16le -ac 2 "$work/fixture.mkv"

start_obs() {
  # Launch the installed app through Launch Services, as Finder does. Only
  # operate on the OBS process started in this otherwise clean account.
  if pgrep -x -u "$(id -u)" OBS >/dev/null; then return 1; fi
  : > "$work/obs.log"
  : > "$work/obs.err"
  open -n -W -a /Applications/OBS.app --stdout "$work/obs.log" --stderr "$work/obs.err" \
    --args --disable-updater --disable-shutdown-check --profile Playback "$@" &
  launcher_pid=$!
  for ((i=0; i<90; i++)); do
    if [[ -z "$obs_pid" ]]; then obs_pid=$(pgrep -x -u "$(id -u)" OBS || true); fi
    if [[ -n "$obs_pid" ]] && nc -z 127.0.0.1 4455 2>/dev/null; then return; fi
    kill -0 "$launcher_pid" 2>/dev/null || break
    sleep 1
  done
  return 1
}
stop_obs() {
  kill -TERM "$obs_pid"
  wait "$launcher_pid"
  grep -q 'Freeing OBS context data' "$work/obs.log" "$work/obs.err"
  obs_pid=
}
echo "Starting the stock OBS rendering control"
testing_stock=true
start_obs --only-bundled-plugins
node scripts/check-macos-live-playback.cjs "$work" --stock
stop_obs

echo "Starting OBS with the installed VDO.Ninja plugin"
testing_stock=false
start_obs
CODEC_BROWSERS=chrome node scripts/check-macos-live-playback.cjs "$work"
stop_obs
