#!/usr/bin/env bash
# Exercise the packaged postinstall against a disposable home on a macOS runner.
set -euo pipefail
postinstall=$1
bundle=$2
fixture=$(mktemp -d)
fixture=$(cd "$fixture" && pwd -P)
trap 'rm -rf "$fixture"' EXIT
account=$(id -un)
test "$account" != root
for scenario in fresh upgrade existing; do
  home="$fixture/$scenario"
  support="$home/Library/Application Support"
  obs="$support/obs-studio"
  plugins="$obs/plugins"
  mkdir -p "$support"
  if [[ $scenario == upgrade ]]; then
    sudo mkdir -p "$plugins"
    sudo chmod 755 "$obs" "$plugins"
    [[ ! -w "$obs" && ! -w "$plugins" ]]
  elif [[ $scenario == existing ]]; then
    mkdir -p "$plugins" "$obs/basic/profiles"
    echo retained > "$obs/basic/profiles/fixture"
    chmod 700 "$obs"
  fi
  for attempt in 1 2; do
    sudo env OBS_VDONINJA_INSTALL_USER="$account" OBS_VDONINJA_USER_HOME="$home" \
      OBS_VDONINJA_SYSTEM_PLUGIN_DIR="$bundle" OBS_VDONINJA_INSTALL_LOG="$fixture/install.log" \
      /bin/sh "$postinstall"
    [[ -w "$obs" && -w "$plugins" ]]
    mkdir -p "$obs/basic/profiles"
    touch "$obs/basic/profiles/test-write"
    codesign --verify --deep --strict "$plugins/obs-vdoninja.plugin"
    test -w "$plugins/obs-vdoninja.plugin"
  done
  if [[ $scenario == existing ]]; then
    [[ $(cat "$obs/basic/profiles/fixture") == retained && $(stat -f %Lp "$obs") == 700 ]]
  fi
  echo "Passed $scenario installation and reinstall as $account"
done
