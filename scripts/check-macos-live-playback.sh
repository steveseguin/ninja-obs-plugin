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
printf '[General]\nMacOSPermissionsDialogLastShown=100\nLastVersion=553648131\n' > "$config/global.ini"
printf '[General]\nFirstRun=true\n[Basic]\nProfile=Playback\nProfileDir=Playback\nSceneCollection=Playback\nSceneCollectionFile=Playback\n' > "$config/user.ini"
printf '{"name":"Playback","current_scene":"Test","current_program_scene":"Test","sources":[{"name":"Test","id":"scene","settings":{"items":[]}}]}' > "$config/basic/scenes/Playback.json"
cat > "$profile/basic.ini" <<'INI'
[General]
Name=Playback
[Output]
Mode=Advanced
[AdvOut]
Encoder=obs_x264
AudioEncoder=ffmpeg_opus
TrackIndex=1
[Video]
BaseCX=640
BaseCY=360
OutputCX=640
OutputCY=360
FPSType=0
FPSCommon=30
INI

# Keep the top row constant for pixel checks and the moving test pattern below it.
colors=(18b428 be2d2d 2d46be b4a01e 28aab4 a52da0 202020 d2d2d2)
pattern="testsrc2=size=640x360:rate=30,format=rgb24"
for i in "${!colors[@]}"; do
  pattern+=",drawbox=x=$((i*80)):y=0:w=80:h=100:color=0x${colors[$i]}:t=fill"
done
ffmpeg -v error -f lavfi -i "$pattern" -f lavfi -i sine=frequency=440:sample_rate=48000 \
  -t 4 -c:v ffv1 -pix_fmt bgr0 -c:a pcm_s16le -ac 2 "$work/fixture.mkv"

/Applications/OBS.app/Contents/MacOS/OBS --disable-updater --disable-shutdown-check \
  --profile Playback --collection Playback > "$work/obs.log" 2>&1 &
obs_pid=$!
for ((i=0; i<90; i++)); do
  if nc -z 127.0.0.1 4455; then break; fi
  kill -0 "$obs_pid" 2>/dev/null || break
  sleep 1
done
if ! nc -z 127.0.0.1 4455; then
  tail -n 60 "$work/obs.log"
  exit 1
fi
CODEC_BROWSERS=chrome node scripts/check-macos-live-playback.cjs "$work"
kill -TERM "$obs_pid"
wait "$obs_pid"
obs_pid=
