#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

PACKAGE_ROOT="$REPO_ROOT/install"
OUTPUT_DIR="$REPO_ROOT/artifacts"
IDENTIFIER="com.vdoninja.obs-plugin"
ARCH="$(uname -m)"
VERSION="$(sed -nE 's/^project\(obs-vdoninja VERSION ([0-9.]+).*/\1/p' "$REPO_ROOT/CMakeLists.txt" | head -1)"
OBS_COMPAT_PREFIX="32.2"
APP_SIGN_IDENTITY="${OBS_VDONINJA_APP_SIGN_IDENTITY:-}"
SIGN_IDENTITY="${OBS_VDONINJA_INSTALLER_SIGN_IDENTITY:-}"
NOTARIZE=0
STAPLE=1
NOTARY_PROFILE="${OBS_VDONINJA_NOTARY_PROFILE:-}"
APPLE_ID="${OBS_VDONINJA_APPLE_ID:-${APPLE_ID:-${appleId-}}}"
NOTARY_TEAM_ID="${OBS_VDONINJA_TEAM_ID:-${APPLE_TEAM_ID:-${TEAM_ID:-${teamId-}}}}"
APPLE_ID_PASSWORD="${OBS_VDONINJA_APPLE_ID_PASSWORD:-${APPLE_ID_PASSWORD:-${appleIdPassword-}}}"
DYLIB_SEARCH_DIRS=()

usage() {
  cat <<USAGE
Usage: $0 [options]

Build a macOS .pkg installer from a staged OBS plugin package root.

The package stores a copy under /Library and the postinstall script syncs it
into the active user's OBS plugin directory. OBS 32.x Apple Silicon loads
third-party .plugin bundles from the user Application Support path.

Options:
  --package-root PATH       Staged package root containing lib/obs-plugins and share/obs/obs-plugins
  --output-dir PATH         Directory for the generated .pkg
  --identifier ID           Package identifier (default: $IDENTIFIER)
  --version VERSION         Package version (default: project version)
  --obs-version-prefix VER  Expected OBS version prefix (default: $OBS_COMPAT_PREFIX)
  --arch ARCH               Output architecture label (default: uname -m)
  --dylib-search-dir PATH   Extra directory for non-system dylibs such as libdatachannel
  --app-sign IDENTITY       Developer ID Application identity for the plugin bundle
  --sign IDENTITY           Developer ID Installer identity for pkgbuild signing
  --notarize                Submit the signed .pkg to Apple notarization and wait
  --notary-profile PROFILE  notarytool keychain profile
  --apple-id ID             Apple ID for notarytool (also reads OBS_VDONINJA_APPLE_ID/appleId)
  --team-id ID              Apple team ID for notarytool (also reads OBS_VDONINJA_TEAM_ID/teamId)
  --apple-id-password PASS  App-specific password for notarytool (prefer env/keychain profile)
  --no-staple               Do not staple after successful notarization
  -h, --help                Show this help
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --package-root)
      PACKAGE_ROOT="$2"
      shift 2
      ;;
    --output-dir)
      OUTPUT_DIR="$2"
      shift 2
      ;;
    --identifier)
      IDENTIFIER="$2"
      shift 2
      ;;
    --version)
      VERSION="$2"
      shift 2
      ;;
    --arch)
      ARCH="$2"
      shift 2
      ;;
    --obs-version-prefix|--obs-major)
      OBS_COMPAT_PREFIX="$2"
      shift 2
      ;;
    --dylib-search-dir)
      DYLIB_SEARCH_DIRS+=("$2")
      shift 2
      ;;
    --app-sign)
      APP_SIGN_IDENTITY="$2"
      shift 2
      ;;
    --sign)
      SIGN_IDENTITY="$2"
      shift 2
      ;;
    --notarize)
      NOTARIZE=1
      shift
      ;;
    --notary-profile)
      NOTARY_PROFILE="$2"
      shift 2
      ;;
    --apple-id)
      APPLE_ID="$2"
      shift 2
      ;;
    --team-id)
      NOTARY_TEAM_ID="$2"
      shift 2
      ;;
    --apple-id-password)
      APPLE_ID_PASSWORD="$2"
      shift 2
      ;;
    --no-staple)
      STAPLE=0
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ -z "$VERSION" ]]; then
  echo "Could not determine package version." >&2
  exit 1
fi

if ! command -v pkgbuild >/dev/null 2>&1; then
  echo "pkgbuild is required. Install Xcode command line tools." >&2
  exit 1
fi

if ! command -v otool >/dev/null 2>&1 ||
  ! command -v install_name_tool >/dev/null 2>&1 ||
  ! command -v codesign >/dev/null 2>&1; then
  echo "otool, install_name_tool, and codesign are required. Install Xcode command line tools." >&2
  exit 1
fi

if [[ "$NOTARIZE" -eq 1 ]]; then
  if ! command -v xcrun >/dev/null 2>&1; then
    echo "xcrun is required for notarization. Install Xcode command line tools." >&2
    exit 1
  fi
  if [[ -z "$APP_SIGN_IDENTITY" || -z "$SIGN_IDENTITY" ]]; then
    echo "--notarize requires both --app-sign and --sign identities." >&2
    exit 1
  fi
  if [[ -z "$NOTARY_PROFILE" && ( -z "$APPLE_ID" || -z "$NOTARY_TEAM_ID" || -z "$APPLE_ID_PASSWORD" ) ]]; then
    echo "--notarize requires --notary-profile or Apple ID/team ID/app-specific password credentials." >&2
    exit 1
  fi
fi

PACKAGE_ROOT="$(cd "$PACKAGE_ROOT" && pwd -P)"
OUTPUT_DIR="$(mkdir -p "$OUTPUT_DIR" && cd "$OUTPUT_DIR" && pwd -P)"

SRC_PLUGIN_DIR=""
if [[ -d "$PACKAGE_ROOT/lib/obs-plugins" ]]; then
  SRC_PLUGIN_DIR="$PACKAGE_ROOT/lib/obs-plugins"
elif [[ -d "$PACKAGE_ROOT/obs-plugins/64bit" ]]; then
  SRC_PLUGIN_DIR="$PACKAGE_ROOT/obs-plugins/64bit"
else
  echo "Could not find plugin binaries in package root: $PACKAGE_ROOT" >&2
  exit 1
fi

SRC_DATA_DIR=""
if [[ -d "$PACKAGE_ROOT/share/obs/obs-plugins/obs-vdoninja" ]]; then
  SRC_DATA_DIR="$PACKAGE_ROOT/share/obs/obs-plugins/obs-vdoninja"
elif [[ -d "$PACKAGE_ROOT/data/obs-plugins/obs-vdoninja" ]]; then
  SRC_DATA_DIR="$PACKAGE_ROOT/data/obs-plugins/obs-vdoninja"
else
  echo "Could not find plugin data directory in package root: $PACKAGE_ROOT" >&2
  exit 1
fi

PLUGIN_BIN=""
for candidate in obs-vdoninja.so libobs-vdoninja.so obs-vdoninja.dylib obs-vdoninja; do
  if [[ -f "$SRC_PLUGIN_DIR/$candidate" ]]; then
    PLUGIN_BIN="$SRC_PLUGIN_DIR/$candidate"
    break
  fi
done

if [[ -z "$PLUGIN_BIN" ]]; then
  echo "Could not find plugin binary in $SRC_PLUGIN_DIR" >&2
  exit 1
fi

STAGE_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/obs-vdoninja-pkg-root.XXXXXX")"
SCRIPTS_DIR="$(mktemp -d "${TMPDIR:-/tmp}/obs-vdoninja-pkg-scripts.XXXXXX")"
trap 'rm -rf "$STAGE_ROOT" "$SCRIPTS_DIR"' EXIT

BUNDLE_DIR="$STAGE_ROOT/Library/Application Support/obs-studio/plugins/obs-vdoninja.plugin"
DST_PLUGIN_DIR="$BUNDLE_DIR/Contents/MacOS"
DST_DATA_DIR="$BUNDLE_DIR/Contents/Resources/data"

mkdir -p "$DST_PLUGIN_DIR" "$DST_DATA_DIR"
cp -a "$PLUGIN_BIN" "$DST_PLUGIN_DIR/obs-vdoninja"
cp -a "$SRC_DATA_DIR"/. "$DST_DATA_DIR"/
ln -s data/locale "$BUNDLE_DIR/Contents/Resources/locale"

for dylib in "$SRC_PLUGIN_DIR"/*.dylib; do
  [[ -f "$dylib" ]] && cp -a "$dylib" "$DST_PLUGIN_DIR/"
done

# Ship a CA-certificate bundle inside the plugin bundle so the bundled OpenSSL
# can verify TLS peers on machines that do not provide their own trust store
# (e.g. a Mac without Homebrew's openssl@3 cert.pem). This must live under
# Contents/Resources, NOT Contents/MacOS: codesign treats every file in a
# bundle's MacOS directory as a nested executable subcomponent and fails the
# whole bundle with "code object is not signed at all" for a plain .pem there.
# The plugin probes Contents/Resources/data at runtime via ../Resources/data.
CA_BUNDLE_NAME="vdoninja-ca-bundle.pem"
CA_BUNDLE_SRC="${OBS_VDONINJA_CA_BUNDLE:-}"
if [[ -z "$CA_BUNDLE_SRC" ]]; then
  ca_candidates=()
  if command -v brew >/dev/null 2>&1; then
    for formula in openssl@3 ca-certificates; do
      prefix="$(brew --prefix "$formula" 2>/dev/null || true)"
      [[ -n "$prefix" ]] || continue
      ca_candidates+=("$prefix/etc/openssl@3/cert.pem" "$prefix/etc/ca-certificates/cert.pem" \
        "$prefix/share/ca-certificates/cacert.pem")
    done
  fi
  ca_candidates+=(/opt/homebrew/etc/openssl@3/cert.pem /usr/local/etc/openssl@3/cert.pem /etc/ssl/cert.pem)
  for candidate in "${ca_candidates[@]}"; do
    if [[ -f "$candidate" ]]; then
      CA_BUNDLE_SRC="$candidate"
      break
    fi
  done
fi
if [[ -n "$CA_BUNDLE_SRC" && -f "$CA_BUNDLE_SRC" ]]; then
  # Follow symlinks (Homebrew's cert.pem is usually a symlink into ca-certificates).
  cp -aL "$CA_BUNDLE_SRC" "$DST_DATA_DIR/$CA_BUNDLE_NAME"
  echo "Bundled CA certificate store from $CA_BUNDLE_SRC"
else
  echo "Warning: no CA certificate bundle found to ship with the plugin; TLS may rely on the host trust store." >&2
fi

cat > "$BUNDLE_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>obs-vdoninja</string>
    <key>CFBundleIdentifier</key>
    <string>$IDENTIFIER</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleExecutable</key>
    <string>obs-vdoninja</string>
    <key>CFBundlePackageType</key>
    <string>BNDL</string>
</dict>
</plist>
PLIST

find_dylib() {
  local name="$1"
  local search_dir

  for search_dir in "$SRC_PLUGIN_DIR" "${DYLIB_SEARCH_DIRS[@]}" /opt/homebrew/opt/openssl@3/lib /opt/homebrew/lib /usr/local/lib; do
    if [[ -f "$search_dir/$name" ]]; then
      printf '%s\n' "$search_dir/$name"
      return 0
    fi
  done

  return 1
}

bundle_dependency() {
  local dep="$1"
  local name
  local source_path

  name="$(basename "$dep")"
  if [[ -f "$DST_PLUGIN_DIR/$name" ]]; then
    return 0
  fi

  if [[ "$dep" = /* && -f "$dep" ]]; then
    source_path="$dep"
  elif source_path="$(find_dylib "$name")"; then
    :
  else
    return 1
  fi

  cp -a "$source_path" "$DST_PLUGIN_DIR/$name"
}

sign_plugin_bundle() {
  if [[ -n "$APP_SIGN_IDENTITY" ]]; then
    while IFS= read -r -d '' file; do
      codesign --force --timestamp --options runtime --sign "$APP_SIGN_IDENTITY" "$file"
    done < <(find "$DST_PLUGIN_DIR" -maxdepth 1 -type f \( -name "*.dylib" -o -name "obs-vdoninja" \) -print0)

    codesign --force --timestamp --options runtime --sign "$APP_SIGN_IDENTITY" "$BUNDLE_DIR"
    codesign --verify --deep --strict --verbose=2 "$BUNDLE_DIR"
  else
    codesign --force --deep --sign - "$BUNDLE_DIR" >/dev/null 2>&1 || true
  fi
}

notarize_package() {
  local -a notary_args

  notary_args=(notarytool submit "$OUTPUT_PKG" --wait --timeout 30m)
  if [[ -n "$NOTARY_PROFILE" ]]; then
    notary_args+=(--keychain-profile "$NOTARY_PROFILE")
  else
    notary_args+=(--apple-id "$APPLE_ID" --team-id "$NOTARY_TEAM_ID" --password "$APPLE_ID_PASSWORD")
  fi

  xcrun "${notary_args[@]}"

  if [[ "$STAPLE" -eq 1 ]]; then
    xcrun stapler staple "$OUTPUT_PKG"
    xcrun stapler validate "$OUTPUT_PKG"
  fi
}

PLUGIN="$DST_PLUGIN_DIR/obs-vdoninja"

# Rewrite Qt framework references to OBS-provided @rpath frameworks and bundle
# non-system dylibs (OpenSSL/libdatachannel) next to the plugin.
otool -L "$PLUGIN" | awk 'NR > 1 {print $1}' | while read -r dep; do
  case "$dep" in
    /usr/lib/*|/System/*) continue ;;
    @rpath/Qt*.framework/*|@rpath/libobs.framework/*|@rpath/obs-frontend-api.dylib|@rpath/libav*.dylib|@rpath/libsw*.dylib)
      continue
      ;;
    */Qt*.framework/*)
      framework_rel="$(printf '%s\n' "$dep" | sed 's|.*/\(Qt[^/]*\.framework/.*\)|\1|')"
      [[ -n "$framework_rel" ]] && install_name_tool -change "$dep" "@rpath/$framework_rel" "$PLUGIN" || true
      ;;
    *)
      if bundle_dependency "$dep"; then
        install_name_tool -change "$dep" "@loader_path/$(basename "$dep")" "$PLUGIN" || true
      fi
      ;;
  esac
done

# Fix bundled dylib install names and cross-references.
for dylib in "$DST_PLUGIN_DIR"/*.dylib; do
  [[ -f "$dylib" ]] || continue
  libbase="$(basename "$dylib")"
  install_name_tool -id "@loader_path/$libbase" "$dylib" 2>/dev/null || true
  otool -L "$dylib" | awk 'NR > 1 {print $1}' | while read -r dep; do
    case "$dep" in
      @*|/usr/lib/*|/System/*) continue ;;
    esac
    if bundle_dependency "$dep"; then
      install_name_tool -change "$dep" "@loader_path/$(basename "$dep")" "$dylib" 2>/dev/null || true
    fi
  done
done

PLUGIN_ARCHES="$(lipo -archs "$PLUGIN" 2>/dev/null || true)"
if [[ -z "$PLUGIN_ARCHES" ]]; then
  echo "Could not determine plugin architecture slices for $PLUGIN" >&2
  exit 1
fi

cat > "$BUNDLE_DIR/Contents/Resources/install-metadata.env" <<METADATA
PLUGIN_VERSION='$VERSION'
PLUGIN_ARCHES='$PLUGIN_ARCHES'
OBS_COMPAT_PREFIX='$OBS_COMPAT_PREFIX'
METADATA

xattr -dr com.apple.quarantine "$BUNDLE_DIR" 2>/dev/null || true
sign_plugin_bundle

cat > "$SCRIPTS_DIR/preinstall" <<PREINSTALL
#!/bin/sh
PLUGIN_ARCHES="$PLUGIN_ARCHES"
LOG_FILE="\${OBS_VDONINJA_INSTALL_LOG:-/Library/Logs/obs-vdoninja-installer.log}"

log() {
  mkdir -p "\$(dirname "\$LOG_FILE")" 2>/dev/null || true
  printf '%s %s\\n' "\$(date '+%Y-%m-%d %H:%M:%S')" "\$*" >> "\$LOG_FILE" 2>/dev/null || true
  echo "\$*"
}

HOST_ARCH="\${OBS_VDONINJA_HOST_ARCH:-\$(uname -m)}"
ARCH_SUPPORTED=0
for arch in \$PLUGIN_ARCHES; do
  if [ "\$arch" = "\$HOST_ARCH" ]; then
    ARCH_SUPPORTED=1
  elif [ "\$arch" = "arm64" ] && [ "\$HOST_ARCH" = "arm64e" ]; then
    ARCH_SUPPORTED=1
  elif [ "\$arch" = "arm64e" ] && [ "\$HOST_ARCH" = "arm64" ]; then
    ARCH_SUPPORTED=1
  fi
done

if [ "\$ARCH_SUPPORTED" -ne 1 ]; then
  log "ERROR: this package contains plugin architecture(s): \$PLUGIN_ARCHES, but this Mac reports: \$HOST_ARCH."
  log "Install the matching OBS VDO.Ninja package for this Mac/OBS architecture."
  exit 1
fi

exit 0
PREINSTALL
chmod +x "$SCRIPTS_DIR/preinstall"

cp "$SCRIPT_DIR/macos-package-postinstall.sh" "$SCRIPTS_DIR/postinstall"
chmod +x "$SCRIPTS_DIR/postinstall"

OUTPUT_PKG="$OUTPUT_DIR/obs-vdoninja-macos-$ARCH.pkg"
PKGBUILD_ARGS=(
  --root "$STAGE_ROOT"
  --scripts "$SCRIPTS_DIR"
  --identifier "$IDENTIFIER"
  --version "$VERSION"
  --install-location "/"
)

if [[ -n "$SIGN_IDENTITY" ]]; then
  PKGBUILD_ARGS+=(--sign "$SIGN_IDENTITY")
fi

pkgbuild "${PKGBUILD_ARGS[@]}" "$OUTPUT_PKG"

if [[ "$NOTARIZE" -eq 1 ]]; then
  notarize_package
fi

echo "Installer created: $OUTPUT_PKG"
