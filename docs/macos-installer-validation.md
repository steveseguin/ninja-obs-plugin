# macOS Installer Validation

Current macOS packages support OBS `32.2.x` and `33.0.x` and use the OBS `32.2.0` build baseline. Users remaining on OBS 32.0-32.1 should use plugin release v1.1.63 or earlier because OBS 32.2 changed its bundled FFmpeg runtime.

## OBS Load Paths

OBS 32.x on macOS loads third-party `.plugin` bundles from the user's OBS plugin directory:

```text
~/Library/Application Support/obs-studio/plugins/%module%.plugin
```

The OBS app bundle path does not need to be `/Applications/OBS.app` for this user-level plugin path to work. A user can run OBS from `/Applications`, `~/Applications`, a renamed folder, or a temporary validation folder and OBS will still scan the user plugin directory.

The `.pkg` installer stores a system copy at:

```text
/Library/Application Support/obs-studio/plugins/obs-vdoninja.plugin
```

During `postinstall`, the installer copies the bundle into the active user's OBS plugin directory. The copy runs as that user so OBS can create profiles on first launch. The installer also restores write access to the two OBS directories that older packages could create as root. Release CI exercises a fresh home, an affected home, and a home with an existing profile, including a second install in each case.

## Compatibility Checks

The macOS `.pkg` scripts perform these checks:

- Fail before install when the Mac CPU architecture is not present in the package's plugin binary.
- Install the bundle into the active user's OBS plugin directory.
- Remove quarantine attributes and verify the installed bundle signature.
- Log detected OBS apps from `/Applications`, `~/Applications`, and Spotlight metadata.
- Warn when detected OBS is outside the supported `32.2.x` and `33.0.x` versions.
- Warn when detected OBS architecture slices do not overlap the plugin architecture slices.
- Warn when OBS is not found, while still installing the plugin into the user OBS plugin directory.

Installer diagnostics are written to:

```text
/Library/Logs/obs-vdoninja-installer.log
```

## Apple Silicon And Intel

The current macOS release artifact is `arm64`:

```text
obs-vdoninja-macos-arm64.pkg
```

That package is valid for Apple Silicon OBS running natively. It is not valid for:

- Intel Macs.
- Apple Silicon Macs running the Intel OBS build under Rosetta.

Those users need a separate `x86_64` package, or a universal package that contains both `arm64` and `x86_64` slices. The current local Xcode SDK does not include `AGL.framework`, which blocks building the OBS 32.x Intel dependency chain on this machine. Build the Intel artifact on a compatible older macOS/Xcode SDK or a known-good Intel runner.

## Signing And Notarization

Release `.pkg` artifacts should be:

- Signed internally with `Developer ID Application` for the `.plugin` bundle and bundled dylibs.
- Signed externally with `Developer ID Installer` for the `.pkg`.
- Submitted to Apple's notary service.
- Stapled before upload.

The package builder supports the same Apple ID/team/app-specific-password environment pattern used by other macOS release scripts:

```bash
export OBS_VDONINJA_APPLE_ID="apple@example.com"
export OBS_VDONINJA_TEAM_ID="TEAMID1234"
export OBS_VDONINJA_APPLE_ID_PASSWORD="app-specific-password"

scripts/build-installer-macos.sh \
  --package-root install \
  --output-dir artifacts \
  --arch arm64 \
  --dylib-search-dir /path/to/libdatachannel/lib \
  --app-sign "Developer ID Application: Steve Seguin (H3CKR5XB3J)" \
  --sign "Developer ID Installer: Steve Seguin (H3CKR5XB3J)" \
  --notarize
```

Alternatively, store notary credentials once and build with `--notary-profile`:

```bash
xcrun notarytool store-credentials obs-vdoninja-notary \
  --apple-id "$OBS_VDONINJA_APPLE_ID" \
  --team-id "$OBS_VDONINJA_TEAM_ID"

scripts/build-installer-macos.sh \
  --package-root install \
  --output-dir artifacts \
  --arch arm64 \
  --app-sign "Developer ID Application: Steve Seguin (H3CKR5XB3J)" \
  --sign "Developer ID Installer: Steve Seguin (H3CKR5XB3J)" \
  --notarize \
  --notary-profile obs-vdoninja-notary
```

If `pkgbuild` hangs while signing on a local machine, unlock the login keychain and grant Apple signing tools access to the private keys:

```bash
security unlock-keychain ~/Library/Keychains/login.keychain-db
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" ~/Library/Keychains/login.keychain-db
```

If multiple valid certificates have the same display name, pass the exact SHA-1 identity from `security find-identity -v -p basic` to `--app-sign` or `--sign`.

Every GitHub Actions run of the release build requires these repository secrets for macOS packages. The workflow
fails during its initial validation job if any are missing, before platform builds begin:

- `MACOS_CERTIFICATE_P12`: base64-encoded `.p12` containing the Developer ID Application and Installer certificates.
- `MACOS_CERTIFICATE_PASSWORD`: password for that `.p12`.
- `MACOS_NOTARY_APPLE_ID`: Apple ID used for notarization.
- `MACOS_NOTARY_TEAM_ID`: Apple developer team ID.
- `MACOS_NOTARY_PASSWORD`: app-specific password for the Apple ID.

Optional identity override secrets are `MACOS_APP_SIGN_IDENTITY` and `MACOS_INSTALLER_SIGN_IDENTITY`.

## Validation Commands

Validate a package payload without installing it:

```bash
scripts/validate-macos-installer.sh \
  --pkg artifacts/obs-vdoninja-macos-arm64.pkg \
  --obs-app /Applications/OBS.app
```

Validate and launch OBS briefly using the package payload:

```bash
scripts/validate-macos-installer.sh \
  --pkg artifacts/obs-vdoninja-macos-arm64.pkg \
  --obs-app /Applications/OBS.app \
  --launch-test
```

Strict release validation requires Developer ID signatures, a notarization staple, and Gatekeeper acceptance:

```bash
scripts/validate-macos-installer.sh \
  --pkg artifacts/obs-vdoninja-macos-arm64.pkg \
  --obs-app /Applications/OBS.app \
  --launch-test \
  --require-notarized
```

Install the package:

```bash
sudo installer -pkg artifacts/obs-vdoninja-macos-arm64.pkg -target /
```

Validate installed user/system bundles and launch OBS:

```bash
scripts/validate-macos-installer.sh \
  --installed \
  --obs-app /Applications/OBS.app \
  --launch-test
```

For release packages, validate installed bundles still carry the Developer ID Application signature:

```bash
scripts/validate-macos-installer.sh \
  --installed \
  --obs-app /Applications/OBS.app \
  --launch-test \
  --require-signed
```

## Manual Matrix

Before publishing a macOS release, cover this matrix:

| Scenario | Expected result |
| --- | --- |
| Apple Silicon Mac, native OBS 32.2.x from `/Applications/OBS.app` | Loads `obs-vdoninja` successfully. |
| Apple Silicon Mac, native OBS 32.2.x from a nonstandard path | Loads from the user plugin directory. |
| Apple Silicon Mac, OBS not installed yet | Installer succeeds and logs that OBS was not found. |
| Apple Silicon Mac, OBS outside the supported versions (for example 31.x or 32.0-32.1) | Installer succeeds but logs an OBS version warning. |
| Apple Silicon Mac running Intel OBS under Rosetta | Installer logs architecture mismatch; OBS will not load the arm64 package. |
| Intel Mac with arm64 package | Installer preinstall fails with a clear architecture error. |
| Intel Mac with future x86_64 package | Should load in the matching supported OBS version. |

The OBS log should include:

```text
Loading module: obs-vdoninja
[VDO.Ninja] Loading VDO.Ninja plugin v<version>
[VDO.Ninja] VDO.Ninja plugin loaded successfully
```

The **macOS live OBS playback** workflow installs the package on a clean Apple-silicon runner, launches the official OBS app, and publishes synthetic video and audio to a temporary stream. Visible Chrome must decode H.264 and a non-silent Opus signal, match the reference colors, and recover after reloading. The job logs OBS render misses, decoded frames, Chrome display drops, and browser animation cadence separately. Run it manually against the release, or supply a successful main packaging run ID to test its signed installer before release.

## November 29, 2026 installer and playback checks

Installing v1.1.87 before the first OBS launch left the user's `obs-studio` directory owned by root. The ordinary user could not create `basic/profiles`. The corrected installer passed fresh installation, repair of the old permissions, and reinstallation over an existing profile. The checks verified profile writes, retained settings, directory permissions, and the installed bundle signature. [Signed package build and tests](https://github.com/steveseguin/ninja-obs-plugin/actions/runs/46309013905)

With the corrected installer, OBS 33.0.3 published H.264 and Opus to Chrome 158 on the same Apple-silicon runner. The viewer decoded 29.8 fps before and after reload with zero encoder skips. Stock OBS running just the test scene on that virtual machine had already missed 132 render frames over eight seconds before the plugin was loaded. This run verifies interoperability. Physical Mac display smoothness requires a hardware test. [OBS and Chrome measurements](https://github.com/steveseguin/ninja-obs-plugin/actions/runs/46310612794)

The 30 fps stress check also recorded a failed interval with 18.9 decoded fps on a separate runner. Select 30 fps to repeat that workload. The default 15 fps call uses the same color, audio, reload and relative frame-rate checks. [30 fps stress result](https://github.com/steveseguin/ninja-obs-plugin/actions/runs/46311450773)

The packaged module loaded against the official OBS 32.2.0 frameworks. In live startup attempts, stock OBS 32.2.0 on macOS 15 and 26, and stock OBS 32.2.2 on macOS 26, exited with third-party plugins disabled before the browser check could run. Live 32.2.x playback on these Mac runners remains unverified. [OBS 32.2.0 on macOS 15](https://github.com/steveseguin/ninja-obs-plugin/actions/runs/46310385899) · [OBS 32.2.0 on macOS 26](https://github.com/steveseguin/ninja-obs-plugin/actions/runs/46311434863) · [OBS 32.2.2 on macOS 26](https://github.com/steveseguin/ninja-obs-plugin/actions/runs/46310388170)

## v1.1.88 playback on Apple silicon hardware

On November 29, 2026, OBS 32.2.2 loaded the signed v1.1.88 bundle extracted from the published installer in a disposable user configuration. The installer checksum and Apple notarization verified. OBS published a 640×360 moving color fixture and tone to Chrome 158.0.8127.37 on the same Mac.

| Target | Decoded fps before / after reload | Chrome dropped / total frames across both samples |
| --- | --- | --- |
| 15 fps | 15.02 / 14.93 | 0 / 301 |
| 30 fps | 29.88 / 29.85 | 0 / 601 |

All four measurement windows passed the reference-color and non-silent Opus checks with zero reported packet loss, freezes or OBS output skips. A separate PCM check accepted the tone and rejected a silent fixture. In the reverse direction, the native OBS source decoded VP9 at 1280×720 and registered non-silent audio. OBS shut down cleanly. These short local runs cover same-machine playback and viewer reload. The hosted-runner results above cover a different environment.

## September 5, 2026 local package cycle

The command-line package installer was exercised on macOS 26.4.1 with OBS
32.2.2 through install, upgrade, uninstall with data preserved, reinstall, full
removal, and final install. Every installed bundle passed strict code-signature
verification. The first upgrade exposed read-only bundled dylibs that `cp -a`
could not overwrite. Copying with replacement enabled fixes that failure while
preserving the package file modes; the complete cycle then passed.

An ad-hoc-signed local `.pkg` also passed payload, architecture, dependency and
script validation. This does not certify Developer ID signing, notarization,
Gatekeeper acceptance, or execution of the privileged Installer.app path.

The ZIP installer also resolves bundled `@rpath` dylib imports to `@loader_path`.
A real process-map check first found the development libdatachannel taking
precedence over its packaged copy. Reinstallation with the corrected paths
loaded the bundled library and passed a fresh multi-viewer publishing smoke test.

Release dependencies must retain the OBS 32.2 macOS 13 minimum. Inspection of a
CI-built package found Homebrew OpenSSL dylibs requiring macOS 26 even though the
plugin itself declared 11.0. The release build now compiles Homebrew's verified
OpenSSL source for macOS 13 and uses that prefix for libdatachannel and the plugin.
Package validation rejects any bundled Mach-O slice requiring a newer OS. Ten
regression cases cover modern/legacy load commands, version ordering, universal
slices and missing metadata. The bad CI package is rejected; a rebuilt local
package passes the deployment-target gate. Running on an actual macOS 13 machine
is still a separate compatibility check.
