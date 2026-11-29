# OBS compatibility and release validation

Updated on 2026-11-29 for OBS [33.0.3](https://github.com/obsproject/obs-studio/releases/tag/33.0.3).
The earlier runtime results below were collected on 2026-09-05.

## How upgrades are handled

OBS checks the API version embedded by the OBS SDK used to build a plugin. The
plugin's own version number does not determine OBS compatibility. Since OBS 32,
the loader rejects a plugin built for a newer major/minor OBS version; it ignores
the patch portion of that check. See the
[OBS module loader](https://github.com/obsproject/obs-studio/blob/32.2.2/libobs/obs-module.c).

Keep the release SDK at **32.2.0**, and test the resulting binary on later supported
OBS releases. Do not raise the SDK baseline to 32.2.2 merely because it is newer.
Passing the API check is necessary but not sufficient: shared libraries, exported
symbols, CPU architecture, and platform runtime requirements must also match.

| Plugin package | Supported OBS band | Build SDK |
| --- | --- | --- |
| Linux native Ubuntu 24.04 x86-64 | 32.2.x | 32.2.0 |
| Linux native Ubuntu 26.04 x86-64 | 32.2.x / 33.0.x | 32.2.0 |
| macOS Apple silicon, primary Windows x64 | 32.2.x / 33.0.x | 32.2.0 |
| Windows x64 legacy (`obs32.0-32.1` filenames) | 32.0.x–32.1.x | 32.0.4 |
| OBS Flatpak x86-64 | Current Flathub stable, tested 33.0.3 | Current Flathub OBS / SDK 26.08 |

The Windows split is necessary because OBS 32.2 moved from FFmpeg 7 to FFmpeg 8,
changing the DLLs imported by the plugin. Linux and macOS do not currently have
legacy packages. Stock Ubuntu 24.04 OBS 30.0.2 is outside the supported range.
Snap and Flatpak require their own runtime/package integration; the native Linux
archive is not a Snap or Flatpak plugin package.

OBS 32.2.2 includes a Windows fix for plugins not loading on the first start after
an OBS upgrade. OBS 32.2 also changes macOS support and may migrate Intel OBS on
Apple silicon to native OBS, which requires matching Apple silicon plugins. See
[upstream release notes](https://github.com/obsproject/obs-studio/releases/tag/32.2.2).

## OBS 33 release gates

The native Linux archive built on Ubuntu 24.04 cannot be reused on a clean
Ubuntu 26.04 OBS 33 installation: the real loader rejected its missing
`libavcodec.so.60` dependency. The separate `-ubuntu26.04` archive uses that
platform's newer FFmpeg runtime while retaining SDK 32.2.0. Package metadata
restricts each installer to its supported OBS bands. CI initializes the actual
plugin on 32.2.0 and each release from 33.0.0 through 33.0.3 for Ubuntu 26.04. The Ubuntu 24.04
matrix and its older-version negative controls remain required.

Windows and macOS release jobs use the official 32.2.0 and 33.0.0 through 33.0.3 runtime
downloads to resolve the packaged plugin's dependencies and call the actual OBS
module loader. Legacy Windows additionally checks 32.0.4 and 32.1.2. These
loader checks verify both the loaded OBS version and the plugin's embedded SDK;
they do not replace interactive or live-media platform qualification.

OBS 33 continues loading the legacy native installation locations. OBS 34 is
outside this release's supported range. See [OBS's migration guidance](https://obsproject.com/kb/legacy-plugin-locations).
Flathub stable includes the Flatpak plugin-loading fix introduced in **33.0.1**. Install the separate
`.flatpak` bundle. See [installed Flatpak media results](flatpak-validation.md).

## OBS 33 installed-package media check

The Ubuntu 26.04 archive from [v1.1.85 tag CI](https://github.com/steveseguin/ninja-obs-plugin/actions/runs/41383844594)
(commit `909f64b`, artifact `13114667296`) was installed into the official OBS
33.0.1 on Ubuntu 26.04.1. After publication, the release archive was downloaded
and confirmed byte-for-byte identical to that tested artifact. The loaded module
path was verified, three native
sources were created/removed, and the Studio UI opened correctly.

A 60-second 720p30 H.264/Opus publishing check passed with both a browser viewer
and simultaneous native audio/video reception: 29.982 decoded fps, zero reported
video drops, packet loss, freezes, OBS render/output skips or new audio
concealment. OBS shut down cleanly. This used synthetic media, software rendering
and peers on the same server; physical capture and WAN/TURN remain unqualified.
[Sanitized results](assets/native-obs33-validation.json).

## macOS installed-bundle playback

The published v1.1.88 Apple silicon bundle passed OBS 32.2.2 to Chrome H.264/Opus playback at 15 and 30 fps, before and after viewer reload. A browser publisher also reached the native OBS VP9 receiver. [Measurements and hosted-runner results](macos-installer-validation.md#v1188-playback-on-apple-silicon-hardware)

## Windows Guest Return playback on November 29, 2026

Portable OBS 33.0.3 loaded the v1.1.87 Windows release DLL and sent a selected
1080p60 source through NVENC H.264 with Opus while the main publisher was active.
Each visible-Chrome result covers four 30-second samples, including viewer reloads.
The display was configured for 1600 × 900 at 60 Hz.

| Visible Chrome | Frames decoded | Display frames dropped / total | OBS render misses / output skips | RTP packet loss / freezes |
| --- | ---: | ---: | ---: | ---: |
| 143.0.7499.4 | 7,201 | 543 / 7,202 (7.5%) | 0 / 0 | 0 / 0 |
| 158.0.8127.88 | 7,205 | 575 / 7,205 (8.0%) | 0 / 0 | 0 / 0 |

In a separate run, Chrome 158 decoded 59.97 fps while its page received 56.8
animation callbacks per second. On the same machine, a local 1080p60 H.264 file
dropped 116 of 1,802 display frames (6.4%) with OBS publishing stopped. A
browser-to-browser H.264 loopback also dropped display frames. These controls
show that this workstation can drop display frames independently of the plugin.
The observed percentages are specific to this setup.

On the same Windows runtime, the released plugin saved `ffmpeg_opus` in a
Simple Output profile when streaming started. The corrected build repaired that
existing value to `opus` on activation. In a separate Advanced Output profile
it selected `ffmpeg_opus`. Chrome received H.264 at 29.9–30.1 fps and non-silent
Opus in both cases, including after a viewer reload.

## Validation performed

The **same plugin built with OBS 32.2.0** was tested against libobs and the frontend
API extracted from the official Ubuntu 24.04 packages:

| Runtime | `obs_open_module` result | Expected outcome |
| --- | --- | --- |
| 32.2.0 | `0` | Accepted |
| 32.2.1 | `0` | Accepted |
| 32.2.2 | `0` | Accepted |
| 32.1.2 | `-4` | Rejected: newer plugin API |
| 32.0.4 | `-4` | Rejected: newer plugin API |

The runtime check starts a real libobs context under Xvfb and calls OBS's module
loader. For compatible runtimes, CI also supplies a Qt application, initializes
the plugin, checks all three source registrations, creates and destroys three
native receiver instances, and shuts down OBS. Each runtime has a 60-second
timeout so startup/destruction hangs fail CI. This harness has no OBS frontend
callbacks or graphics context, so frontend/graphics diagnostics are expected;
it does not test dock integration, rendering, or live streaming. Windows and
macOS runtime behavior must still be tested on those systems.

A separate manual check launched the official OBS 32.2.2 GUI under Xvfb with
the packaged plugin. The Studio dock and tools action registered, startup
completed, and closing OBS normally completed RTC cleanup and reported zero
OBS memory leaks. This requires the full OBS runtime dependencies (including
its FFmpeg/AAC module dependencies); extracting a `.deb` alone does not install
them. This GUI check did not publish or receive live media.

The extracted Linux archive also passed immediate ELF symbol resolution, private
libdatachannel lookup, and embedded SDK-version checks. Install/uninstall tests
exercise real ELF fixtures inside a disposable chroot, including both `/usr` and
`/usr/local`, per-user installs, duplicate copies, missing dependencies, and
incompatible OBS versions. The normal and ASan/UBSan unit suites passed all 707
tests with the single-byte test locale available.

## Repeat the checks

Initialization requires Ubuntu's `python3-pyqt6`; use `/usr/bin/python3` so the
system Qt binding is available. Omit `--initialize` for incompatible runtimes.

```bash
sudo python3 tests/test-linux-package.py

# Supply only the OBS runtime library directory, not the libdatachannel build directory.
LD_LIBRARY_PATH=/path/to/obs/runtime/lib \
  python3 scripts/validate-linux-package.py /path/to/obs-vdoninja.so

LD_LIBRARY_PATH=/path/to/obs/runtime/lib \
  xvfb-run -a --server-args='-screen 0 1280x720x24 -extension GLX' \
  /usr/bin/python3 scripts/validate-linux-obs-runtime.py \
  /path/to/obs-vdoninja.so /path/to/plugin/data \
  --runtime-version 32.2.2 --expect compatible --initialize
```

`.github/workflows/linux.yml` runs the release build, extracted-archive checks,
installer regressions, and the official-runtime matrix on main and pull requests.
The tag workflow reuses that exact workflow before publishing artifacts.

For each new OBS release, review upstream release notes and dependencies, add its
runtime to the compatibility checks, and test the existing plugin binary first.
For a new minor/major version, do not widen the advertised range until runtime
and live OBS tests pass. Only introduce another binary when changed dependencies
or required newer APIs make it necessary. Keep `build.yml`, `linux.yml`, Windows
matrix settings, installation guidance, and release notes aligned.

## Release entrypoint

Use `scripts/release.ps1`. A local rehearsal in an isolated clone with no remote
successfully ran `-Action cut -Bump patch`, including formatting, all unit tests,
version synchronization, changelog promotion, release commit, and annotated tag.
That rehearsal did not publish anything or change the real repository's version.

For an actual release, after reviewing green CI and platform validation:

```powershell
./scripts/release.ps1 -Action cut -Bump patch -Push
```

Tag CI checks metadata before packaging. The release publication job runs only
for `v*` tags. A manual run of `build.yml` on main builds and validates artifacts
without creating a release. Policy tests also enforce that the Windows linked
runtime checks remain required and that malformed workflow wiring is rejected.

## Native media and live alpha interoperability

Linux CI also builds the synthetic VP9 alpha publisher and runs the `release-linked` native media suite against real libdatachannel and FFmpeg.
These exercise receiver behavior, owner lifetime, and decoded alpha composition;
no live signaling service is needed for these required checks.

For an optional live check against the current browser implementation:

```bash
# Add these options to the configured plugin build with OBS/FFmpeg/libdatachannel available.
cmake -B build-linux -DBUILD_NATIVE_MEDIA_LINKED_GATE=ON -DBUILD_PUBLISHER_TOOL=ON
cmake --build build-linux
ctest --test-dir build-linux -L release-linked --no-tests=error --output-on-failure
npm ci
npx playwright install chromium
node scripts/playwright-native-alpha-smoke.cjs build-linux/vp9-alpha-publisher
```

The POSIX smoke test publishes synthetic frames to a random stream ID, checks
that the browser continuously decodes both `video` and `video-alpha` as VP9,
reloads the viewer, and requires a clean publisher exit with an active viewer.
It writes diagnostics to `artifacts/native-alpha-smoke/`. A forced termination
fails the test. `VDO_BASE_URL` defaults to `https://vdo.ninja/alpha/`;
`VDO_TEST_PASSWORD` overrides the test password. External signaling/network
failures can fail this optional check, so it is not a required CI gate.

Protocol comparisons use the root sources in the upstream
[obsninja repository](https://github.com/obsninja/obsninja) (checked out as
`~/code/vdoninja` on this machine). Preserve the native dual-track VP9 alpha
extension used by the Windows game-capture application. Browser decoding of both
tracks proves transport and codec interoperability; it does not prove browser
transparency composition or execution of the Windows application. The linked
receiver tests separately check BGRA alpha composition.
