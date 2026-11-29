#!/bin/sh
SYSTEM_PLUGIN_DIR="${OBS_VDONINJA_SYSTEM_PLUGIN_DIR:-/Library/Application Support/obs-studio/plugins/obs-vdoninja.plugin}"
LOG_FILE="${OBS_VDONINJA_INSTALL_LOG:-/Library/Logs/obs-vdoninja-installer.log}"

log() {
  mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || true
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE" 2>/dev/null || true
  echo "$*"
}

read_info_plist() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null || true
}

bundle_arches() {
  local binary="$1/Contents/MacOS/OBS"
  [ -f "$binary" ] || binary="$1/Contents/MacOS/obs"
  [ -f "$binary" ] || return 0
  lipo -archs "$binary" 2>/dev/null || true
}

arch_overlap() {
  local left="$1"
  local right="$2"
  local arch
  for arch in $left; do
    case " $right " in
      *" $arch "*) return 0 ;;
    esac
    if [ "$arch" = "arm64" ]; then
      case " $right " in *" arm64e "*) return 0 ;; esac
    elif [ "$arch" = "arm64e" ]; then
      case " $right " in *" arm64 "*) return 0 ;; esac
    fi
  done
  return 1
}

find_obs_apps() {
  local user_home="$1"
  local dir

  for dir in /Applications "$user_home/Applications"; do
    [ -d "$dir" ] || continue
    find "$dir" -maxdepth 3 -name "OBS.app" -type d -print 2>/dev/null
  done

  if command -v mdfind >/dev/null 2>&1; then
    mdfind "kMDItemCFBundleIdentifier == 'com.obsproject.obs-studio'" 2>/dev/null | while read -r app; do
      [ -d "$app" ] && printf '%s\n' "$app"
    done
  fi
}

log "Installing OBS VDO.Ninja plugin."

METADATA="$SYSTEM_PLUGIN_DIR/Contents/Resources/install-metadata.env"
if [ -f "$METADATA" ]; then
  # shellcheck disable=SC1090
  . "$METADATA"
fi

PLUGIN_VERSION="${PLUGIN_VERSION:-unknown}"
PLUGIN_ARCHES="${PLUGIN_ARCHES:-$(lipo -archs "$SYSTEM_PLUGIN_DIR/Contents/MacOS/obs-vdoninja" 2>/dev/null || true)}"
OBS_COMPAT_PREFIX="${OBS_COMPAT_PREFIX:-32.2}"

if [ -z "$PLUGIN_ARCHES" ]; then
  log "WARNING: could not determine installed plugin architecture slices."
else
  log "Plugin version: $PLUGIN_VERSION; architecture slice(s): $PLUGIN_ARCHES."
fi

verify_bundle_signature() {
  if codesign --verify --deep --strict "$1" >/dev/null 2>&1; then
    log "Code signature verified: $1"
  else
    log "WARNING: code signature verification failed for $1"
  fi
}

xattr -dr com.apple.quarantine "$SYSTEM_PLUGIN_DIR" 2>/dev/null || true
verify_bundle_signature "$SYSTEM_PLUGIN_DIR"

CONSOLE_USER="${OBS_VDONINJA_INSTALL_USER:-$(stat -f %Su /dev/console 2>/dev/null || true)}"
if [ -z "$CONSOLE_USER" ] || [ "$CONSOLE_USER" = "root" ] || [ "$CONSOLE_USER" = "_mbsetupuser" ]; then
  CONSOLE_USER="${SUDO_USER:-}"
fi

if [ -n "$CONSOLE_USER" ] && [ "$CONSOLE_USER" != "root" ] && id "$CONSOLE_USER" >/dev/null 2>&1; then
  USER_HOME="${OBS_VDONINJA_USER_HOME:-$(dscl . -read "/Users/$CONSOLE_USER" NFSHomeDirectory 2>/dev/null | sed 's/^NFSHomeDirectory: //')}"
  if [ -z "$USER_HOME" ]; then
    USER_HOME="/Users/$CONSOLE_USER"
  fi

  USER_PLUGIN_DIR="${OBS_VDONINJA_USER_PLUGIN_DIR:-$USER_HOME/Library/Application Support/obs-studio/plugins/obs-vdoninja.plugin}"
  # Older packages could create both directories as root before OBS's first run.
  # Only repair the two physical directories in the user's home. Operating on
  # the current directory keeps the ownership change on the directory checked.
  obs_dir="$USER_HOME/Library/Application Support/obs-studio"
  if [ "$USER_PLUGIN_DIR" = "$obs_dir/plugins/obs-vdoninja.plugin" ]; then
    for dir in "$obs_dir" "$obs_dir/plugins"; do
      if [ -d "$dir" ] && ! sudo -u "$CONSOLE_USER" test -w "$dir"; then
        (cd -P "$dir" && [ "$(pwd -P)" = "$dir" ] && [ "$(stat -f %u .)" = 0 ] &&
          chown "$CONSOLE_USER" .) || {
          log "Could not restore write access for $CONSOLE_USER to $dir"
          exit 1
        }
      fi
    done
  fi
  # Create and replace user files with the same privileges as OBS itself.
  if ! sudo -u "$CONSOLE_USER" /bin/sh -eu -c '
    source_bundle=$1
    destination=$2
    parent=$(dirname "$destination")
    mkdir -p "$parent"
    stage=$(mktemp -d "$parent/.obs-vdoninja.XXXXXX")
    cleanup_stage() { rm -rf "$stage"; }
    trap cleanup_stage EXIT
    ditto "$source_bundle" "$stage/new.plugin"
    if [ -e "$destination" ] || [ -L "$destination" ]; then
      mv "$destination" "$stage/previous.plugin"
    fi
    if ! mv "$stage/new.plugin" "$destination"; then
      if [ -e "$stage/previous.plugin" ] || [ -L "$stage/previous.plugin" ]; then
        mv "$stage/previous.plugin" "$destination" || { trap - EXIT; exit 1; }
      fi
      exit 1
    fi
  ' sh "$SYSTEM_PLUGIN_DIR" "$USER_PLUGIN_DIR"; then
    log "Could not install the user OBS plugin bundle at $USER_PLUGIN_DIR"
    exit 1
  fi
  verify_bundle_signature "$USER_PLUGIN_DIR"

  log "Installed user OBS plugin bundle: $USER_PLUGIN_DIR"

  OBS_APPS="$(find_obs_apps "$USER_HOME" | sort -u)"
  if [ -n "$OBS_APPS" ]; then
    printf '%s\n' "$OBS_APPS" | while read -r obs_app; do
      [ -n "$obs_app" ] || continue
      obs_version="$(read_info_plist "$obs_app" CFBundleShortVersionString)"
      obs_arches="$(bundle_arches "$obs_app")"

      log "Detected OBS app: $obs_app; version: ${obs_version:-unknown}; architecture slice(s): ${obs_arches:-unknown}."

      case "$obs_version" in
        "$OBS_COMPAT_PREFIX".*|33.0.*) ;;
        "")
          log "WARNING: could not determine OBS version for $obs_app. This plugin package targets OBS $OBS_COMPAT_PREFIX.x or 33.0.x."
          ;;
        *)
          log "WARNING: $obs_app is OBS $obs_version. This plugin package targets OBS $OBS_COMPAT_PREFIX.x or 33.0.x."
          ;;
      esac

      if [ -n "$obs_arches" ] && [ -n "$PLUGIN_ARCHES" ] && ! arch_overlap "$obs_arches" "$PLUGIN_ARCHES"; then
        log "WARNING: $obs_app architecture slice(s) [$obs_arches] do not overlap plugin slice(s) [$PLUGIN_ARCHES]. OBS will not load this package."
      fi
    done
  else
    log "WARNING: OBS.app was not found in /Applications or $USER_HOME/Applications. The plugin was still installed to OBS's user plugin directory."
  fi
else
  log "WARNING: could not determine the active console user; installed only the system copy at $SYSTEM_PLUGIN_DIR."
fi

exit 0
