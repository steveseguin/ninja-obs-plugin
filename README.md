# OBS Plugin for VDO.Ninja

[![CI](https://github.com/steveseguin/ninja-obs-plugin/actions/workflows/ci.yml/badge.svg)](https://github.com/steveseguin/ninja-obs-plugin/actions/workflows/ci.yml)
[![License: AGPL-3.0-only](https://img.shields.io/badge/License-AGPL--3.0--only-blue.svg)](LICENSE)

Native OBS Studio plugin for [VDO.Ninja](https://vdo.ninja), with WebRTC publishing and ingest paths integrated directly into OBS workflows.

[Screenshots and demo videos](media-assets/README.md) | [Machine-readable media manifest](media-assets/manifest.json)

## What Is VDO.Ninja?

VDO.Ninja is a low-latency WebRTC platform used for live production, remote guests, room-based contribution, and browser-based return feeds. It is commonly used with OBS, often via Browser Sources and links like:

- `https://vdo.ninja/?push=YourStreamID`
- `https://vdo.ninja/?view=YourStreamID`

### Download, Install, and Use

- Download latest build: [Releases](https://github.com/steveseguin/ninja-obs-plugin/releases)
- Install steps: [INSTALL.md](INSTALL.md)
- Linux install: [INSTALL.md#install-linux](INSTALL.md#install-linux)
- macOS install: [INSTALL.md#install-macos](INSTALL.md#install-macos)
- macOS multichannel audio interfaces: [Scarlett 1-2 + 3-4 routing guide](https://steveseguin.github.io/ninja-obs-plugin/macos-multichannel-audio.html)
- Receive a compatible six-channel stream in OBS: [Native 5.1 audio guide](https://steveseguin.github.io/ninja-obs-plugin/six-channel-audio.html)
- Play the OBS program in a compatible WHEP player: [WHEP setup guide](https://steveseguin.github.io/ninja-obs-plugin/whep.html)
- macOS installer validation: [docs/macos-installer-validation.md](docs/macos-installer-validation.md)
- Build requirements and source build guide: [BUILDING.md](BUILDING.md)
- Web quick start (post-install): [GitHub Pages Quick Start](https://steveseguin.github.io/ninja-obs-plugin/#quick-start)
- First-run usage guide: [QUICKSTART.md](QUICKSTART.md)
- Full docs: [README Quick Start](#quick-start)

Open **Tools -> VDO.Ninja Studio** to see the installed plugin version in the dock footer.
The plugin quietly checks GitHub for a stable release once a day, with the last check
remembered across OBS restarts. The footer shows **You're up to date**, **New version
available**, or **Update check unavailable** if the check fails. Prereleases do not
trigger update notices. **Releases** opens the GitHub releases page in your browser;
there are no update popups, automatic downloads, or automatic installs.

Choose the package that matches the installed OBS version:

| Platform | OBS version | Release package |
| --- | --- | --- |
| Windows | `32.2.x` or `33.0.x` | `obs-vdoninja-windows-x64-setup.exe` (recommended) or `obs-vdoninja-windows-x64.zip` |
| Windows | `32.0.x` or `32.1.x` | The package whose filename contains `obs32.0-32.1` |
| Linux (Ubuntu 24.04) | `32.2.x` | `obs-vdoninja-linux-x86_64.tar.gz` |
| Linux (Ubuntu 26.04) | `32.2.x` or `33.0.x` | `obs-vdoninja-linux-x86_64-ubuntu26.04.tar.gz` |
| Linux (Flatpak, x86-64) | Current Flathub OBS, SDK `26.08` | `obs-vdoninja-linux-x86_64.flatpak` |
| macOS (Apple silicon) | `32.2.x` or `33.0.x` | `obs-vdoninja-macos-arm64.pkg` (recommended) or the matching ZIP |

OBS 32.2 changed its bundled FFmpeg runtime, so the Windows binaries for OBS 32.0-32.1 and OBS 32.2 are not interchangeable. This release does not provide prebuilt packages for OBS 31.x or older and does not claim compatibility with future OBS versions beyond 33.0.x.

See [OBS compatibility and release validation](docs/obs-compatibility-and-release-validation.md)
for upgrade policy and the tested Linux runtime versions. Release binaries stay on
the oldest supported SDK in their compatibility band; testing a newer OBS does
not require raising that build baseline.

## Why This Plugin Exists

Using VDO.Ninja only through Browser Sources can be limiting for some production workflows. This plugin adds tighter OBS integration so users can:

- Publish directly from OBS output settings to VDO.Ninja.
- Manage inbound room/view streams with less manual setup.
- Receive compatible VP9 alpha streams for transparent avatars or graphics when paired with Game Capture.
- Configure advanced signaling, salt, and ICE behavior from plugin settings.
- Keep media workflows closer to OBS native controls.

## Core Value

- Faster setup for repeat production workflows.
- Better control of stream/session behavior from OBS.
- Multi-viewer capable publish path.
- Optional data-channel metadata hooks for inbound automation.

## Why Not Just WHIP/WHEP?

WHIP/WHEP is excellent for standards-based ingest/egress, especially for server/CDN pipelines.  
This plugin supports live interactive VDO.Ninja workflows. You can also enable its WHEP endpoint to let a WHEP player watch the OBS stream. [WHEP setup guide](https://steveseguin.github.io/ninja-obs-plugin/whep.html)

Where this plugin + VDO.Ninja is often stronger:

- **Peer-to-peer first:** very low-latency contribution paths for live production use.
- **One publisher, many direct viewers:** practical multi-viewer room workflows.
- **VDO.Ninja ecosystem support:** room semantics, link-based routing, data-channel metadata patterns.
- **OBS workflow integration:** stream IDs, password/salt behavior, signaling and ICE controls in one place.

Where WHIP/WHEP is often stronger:

- **Simple standards-only server ingest** to a media server/CDN.
- **Centralized distribution architectures** where every viewer goes through infrastructure.
- **Interoperability-first deployments** with minimal platform-specific behavior.

In practice, many teams use both: VDO.Ninja workflows for interactive contribution and WHIP/WHEP for specific distribution paths.

## Current Status

- Publishing (`OBS -> VDO.Ninja`) is the primary stable path.
- Multi-viewer publishing is supported and tested end-to-end.
- Auto-inbound management can create/update Browser Sources from room/data-channel events.
- `VDO.Ninja Source` defaults to a browser-backed viewer path; `Use Native Receiver (Experimental)` switches to an experimental native VP9/H.264/HEVC/AV1 video and Opus audio receive path.
- Compatible dual-track VP9 alpha senders can preserve transparency in the native receiver. The tested user-facing path is [Game Capture](https://github.com/steveseguin/game-capture) publishing a Spout2 avatar/graphics source with VP9 alpha enabled.
- Plugin injects a `VDO.Ninja` destination into OBS Stream service list via `rtmp-services` catalog compatibility.
- `Tools -> VDO.Ninja Studio` provides basic publish setup, Go Live/Stop controls, generated links, and runtime peer stats. The Publish tab’s Advanced Settings contain the WHEP link key and local UDP port range.
- Locale fallback to built-in English strings is supported if locale files are missing.
- Remote OBS control is not yet a fully hardened command surface.

## Quick Start

### 1. Install

Download the latest package from [Releases](https://github.com/steveseguin/ninja-obs-plugin/releases).

- Linux, Ubuntu 24.04 / OBS 32.2.x: `obs-vdoninja-linux-x86_64.tar.gz`
- Linux, Ubuntu 26.04 / OBS 32.2.x or 33.0.x: `obs-vdoninja-linux-x86_64-ubuntu26.04.tar.gz`
- Linux, current OBS Flatpak: `obs-vdoninja-linux-x86_64.flatpak`
- Windows, OBS 32.2.x/33.0.x installer: `obs-vdoninja-windows-x64-setup.exe`
- Windows, OBS 32.2.x/33.0.x portable/manual package: `obs-vdoninja-windows-x64.zip`
- Windows, OBS 32.0.x-32.1.x legacy installer: `obs-vdoninja-windows-x64-obs32.0-32.1-setup.exe`
- Windows, OBS 32.0.x-32.1.x legacy package: `obs-vdoninja-windows-x64-obs32.0-32.1.zip`
- macOS Apple silicon, OBS 32.2.x/33.0.x installer: `obs-vdoninja-macos-arm64.pkg`
- macOS Apple silicon, OBS 32.2.x/33.0.x ZIP fallback: `obs-vdoninja-macos-arm64.zip`

The macOS `.pkg` release artifact should be Developer ID signed, notarized, and stapled. The ZIP fallback is available for manual installs and troubleshooting.

Each release archive includes:

- `INSTALL.md` (quick install instructions)
- `QUICKSTART.md` (offline first-run workflow copy)
- `install.cmd` + `install.ps1` on Windows, or `install.sh` on Linux/macOS
- `uninstall.cmd` + `uninstall.ps1` on Windows, or `uninstall.sh` on Linux/macOS

Windows recommendation:

1. Use the setup `.exe` for normal installs/uninstalls.
2. Confirm the OBS folder in setup. Custom and portable builds are supported: browse to their root or use **Select obs64.exe...**. ZIP scripts remain available for manual installation.
3. For OBS `32.2.x` or `33.0.x`, use the primary Windows download. For OBS `32.0.x` or `32.1.x`, use the filename containing `obs32.0-32.1`.
4. Use the web quick-start guide after install: `https://steveseguin.github.io/ninja-obs-plugin/#quick-start`.

Portable OBS note: if launching from terminal, start `obs64.exe` from `bin\64bit` (or set `Start-Process -WorkingDirectory` to `bin\64bit`) to avoid `Failed to load theme`.

### 2. Publish to VDO.Ninja

1. OBS -> `Settings` -> `Stream`
2. Service: `VDO.Ninja`
3. `Server` should stay at default (`wss://wss.vdo.ninja:443`) unless self-hosting or troubleshooting signaling; `wss://proxywss.rtc.ninja:443` is available as a fallback.
4. For basic setup, open OBS -> `Tools` -> `VDO.Ninja Studio` and enter the stream ID, password, and optional room.
5. `Stream Key` remains visible in OBS for compatibility; if you use it directly, set your stream ID or an advanced envelope:
   - URL: `https://vdo.ninja/?push=<StreamID>&password=<Password>&room=<RoomID>&salt=<Salt>&wss=<WSS_URL>`
   - Compact: `<StreamID>|<Password>|<RoomID>|<Salt>|<WSS_URL>`
6. Click `Start Streaming`

Studio note: `Go Live`/`Stop` use the same OBS `Start Streaming`/`Stop Streaming` pipeline and active stream slot. In **Guest Return**, choose **OBS Program**, a video source, or a scene under **Video source**. This independent H.264/Opus feed can run alongside a public stream. Select a return audio track that excludes the guest in OBS's Advanced Audio Properties; see [the guest-return setup](QUICKSTART.md#guest-return-alongside-a-public-stream). When VDO.Ninja is the active service, Studio preserves its advanced settings when you click **Go Live**. Use **Copy Viewer Link** while live to share the running session’s stream ID, room, password, salt and signaling settings.

The plugin parses stream-key URLs like:

```text
https://vdo.ninja/?push=<StreamID>&password=<Password>&room=<RoomID>&salt=<Salt>&wss=<WSS_URL>
```

Viewer URL pattern:

```text
https://vdo.ninja/?view=<StreamID>
https://vdo.ninja/?view=<StreamID>&password=<Password>
https://vdo.ninja/?view=<StreamID>&room=<RoomID>&solo
https://vdo.ninja/?view=<StreamID>&room=<RoomID>&solo&password=<Password>
```

### Publishing codecs and green-screen color

Choose the streaming video encoder under **Settings -> Output -> Advanced**. The plugin publishes the codec that encoder actually produces: **H.264, HEVC/H.265, or AV1**. H.264 remains the default. The viewer must support the selected codec and profile; changing a viewer URL cannot transcode the stream. The native receiver supports HEVC and AV1 as well as H.264 and VP9. The separate Guest Return still uses H.264.

| Platform / encoder | Publishing route |
| --- | --- |
| macOS | OBS Apple VideoToolbox H.264 / HEVC hardware encoders when available. AV1 requires an available software encoder; this change adds no Apple AV1 hardware encoder. |
| NVIDIA | OBS NVENC H.264 / HEVC; AV1 on GPUs where OBS exposes an AV1 encoder. |
| AMD | OBS AMF on Windows, or an available OBS Linux encoder such as VAAPI. Codec availability depends on the GPU, driver and OBS build. |
| Intel | OBS Quick Sync on Windows, or an available OBS Linux encoder such as VAAPI. HEVC/AV1 availability depends on the GPU and driver. |
| Linux / software | Any installed OBS encoder producing H.264, HEVC or AV1 can use this output. The plugin does not bundle encoder drivers. |

For SDR green screens, use matching color settings throughout the camera, capture app and OBS pipeline. The native receiver now uses each decoded frame's **color matrix and full/limited range** instead of assuming BT.601 limited range. It does not reduce colors to a palette. Lossy compression and NV12's 4:2:0 chroma subsampling still affect edges: choosing HEVC alone does not create 4:4:4 color. HEVC profile/tier/level are advertised from the encoder's SPS, including range-extension profiles, and AV1 parameters come from its sequence header. Viewers with incompatible profiles are rejected.

HEVC/AV1 use standard **8-bit 4:2:0 (NV12)** by default, including when OBS's canvas uses I444 or P010. **Preserve OBS source color format (HEVC/AV1)** in the service's advanced settings is explicitly opt-in: it lets the encoder negotiate the configured format instead. For a controlled native-to-native setup, an encoder accepting OBS **I444** can preserve 4:4:4 chroma through HEVC; both endpoints must support that profile. Start streaming before a shared recording so the plugin can configure the encoder. Main10/P010 input and HDR are separate concerns: the current native output is **8-bit BGRA**, with no HDR tone mapping or wide-gamut conversion. This is not an end-to-end 10-bit/HDR workflow. VP9 dual-track transparency remains a separate mode.

Browser qualification is codec **and profile** specific. Local Windows checks used installed Chrome 143 and isolated Playwright Firefox 146/155 with Cisco OpenH264 installed:

| Stream | Chrome | Firefox |
| --- | --- | --- |
| H.264, NV12, BT.709 limited | Clean video/audio and color checks pass | Clean video/audio and color checks pass |
| HEVC Main / Main10 | Video/audio and color checks pass | HEVC absent from WebRTC capabilities |
| HEVC 4:4:4 (explicit opt-in) | Profile unsupported | Profile unsupported |
| AV1, BT.709 limited | Color check passes | Color check fails (up to 25/255 per channel) |
| AV1, explicitly selected BT.601 limited, 640x360 | Color check passes | Color check passes |
| AV1, 1280x720 at 60 FPS, encoder level-idx 8 | Rejected: receiver advertises level-idx 5 | Rejected: omitted level-idx defaults to 5 |

Firefox's AV1 BT.709 result matches Mozilla's [decoded color-space metadata issue](https://bugzilla.mozilla.org/show_bug.cgi?id=2016862). Do not treat codec availability as green-screen color qualification, or silently change the OBS matrix to work around it. H.264 remains the default. Unsupported answers are rejected without silently transcoding or reducing chroma. The BT.601 result above is a measured workaround at the stated resolution, not a guarantee for every receiver or resolution.

AV1's [RTP offer/answer rules](https://aomediacodec.github.io/av1-rtp-spec/#723-usage-with-the-sdp-offeranswer-model) require the sender to stay within the receiver's advertised level and tier. The 720p60 native-to-native check passed at about 8 Mbps with a 120-frame GOP; the browser check failed negotiation. The plugin does not rewrite a level-8 bitstream as level 5 to bypass that constraint. H.264 1080p60 passed both browsers at about 12 Mbps with a 120-frame GOP and no measured output/render drops. OBS CPU was 13–14% for that workload, including software decoding of the lossless moving-texture fixture; this is not a plugin-only CPU measurement or a cross-machine benchmark.

Loss qualification is separate from clean playback. A local TURN proxy dropped every 50th downstream datagram (approximately 2%, including control/audio). The publisher now negotiates the WebRTC color-space RTP extension and sends SDR matrix/range metadata on the last packet of each frame when the viewer accepts it. Chrome 143 H.264 passed the updated loss thresholds with NACK recovery at about 6 Mbps. The first metadata run recorded about 30 FPS, no freezes and 1/255 color error. Repeating with the focused release DLL recorded 24 FPS, one freeze and 7/255 error initially, then 30 FPS, no freezes and 1/255 error after viewer reload. Earlier runs without this metadata recorded color shifts/freezes and remain in the local evidence. Chrome 143 AV1 at 640x360/BT.601 also recovered through NACK without measured freezes or color shifts. Firefox 155 did not negotiate this extension; its clean H.264 check passed, but its AV1 BT.709 limitation remains. Firefox did not establish a connection through this local TURN fixture, even with loopback enabled, so Firefox loss behavior remains unqualified. These finite runs are not a guarantee against every network failure.

The sibling-app review found that Windows Game Capture and Video Mixer already publish hardware H.264/HEVC/AV1, with software VP9 available. Their ordinary NV12 routes use BT.601 limited-range conversion and need that metadata preserved on reception. Game Capture's macOS beta has native VideoToolbox H.264/HEVC plus software VP9/AV1; its Linux parity branch has NVENC and opt-in VAAPI work. Those branches are not a claim of cross-platform qualification. No palette reduction was found in the reviewed publishing paths. Game Capture's ordinary video uses predictive encoding; its special VP9 alpha path deliberately uses every-frame keyframes for color/alpha pairing. That transparency mode has a different CPU/bandwidth cost and should not be selected merely to key a green screen. Codec quantizer limits such as `qmax` are not palette limits.

Real OBS validation is reproducible with `scripts/run-codec-native-e2e.py`: two isolated portable instances, verified loaded DLL paths, lossless RGB reference patches, a grayscale ramp, moving video and audio, viewer reconnect, publisher restart, and clean shutdown. It saves screenshots, recordings, logs and measurements. See the changelog for the locally validated combinations; macOS and Linux require their own runtime checks.

`scripts/run-codec-qualification.py --output artifacts/codecs/my-run --ffmpeg PATH_TO_FFMPEG` runs a finite Windows hardware/options matrix sequentially. Use `--only` with comma-separated case names to select available encoders. It covers duplication Off/Low/Medium/High, audio RED/Opus fallback, adaptive CBR and quality-based encoding, standard/opt-in color formats, full/limited range, and 30/60 FPS workloads. A recording sharing the actual streaming encoder is probed for bitrate, GOP length, pixel format and presentation/decode order. Intel HEVC low-delay GPB pictures can be labelled B without reordering; the gate checks timestamps rather than rejecting that label. `--browser-ice` accepts a disposable TURN configuration for the loss cases; route it through `scripts/udp-loss-proxy.cjs`, retain its drop counters, and verify the selected browser candidate is relay. The Firefox fixture permits loopback TURN only in its disposable test profile. These cases do not install or reconfigure the user's OBS/browser profiles.

The browser harness defaults to installed Chrome and the newest installed Playwright Firefox. `CODEC_CHROME_EXECUTABLE`, `CODEC_FIREFOX_EXECUTABLE`, and `CODEC_BROWSERS=chrome,firefox` select an explicit installation/subset; reports record the actual browser version. `--browser-check --browser-only` on the individual runner isolates browser comparisons, including `--plugin` pointing to an older DLL. A browser-only result is not native-receiver qualification.

H.264/Opus, packet duplication Off, audio RED Off, and adaptive bitrate Off remain the defaults. Video ULPFEC is not implemented or advertised; the checks do not count duplication as ULPFEC. The browser loss workflow exercises NACK recovery over real encrypted RTCP. Sanitizer fuzzing is a separate parser gate, covering HEVC/AV1 fragmentation/reassembly, RTP, VP9 descriptors, SDP profile parameters, RTCP/NACK and RED:

```bash
# Linux/WSL with Clang; no OBS SDK required. Keep the corpus between runs.
cmake -S . -B build-fuzz -DBUILD_PLUGIN=OFF -DBUILD_TESTS=OFF -DBUILD_CODEC_FUZZER=ON -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++
cmake --build build-fuzz
mkdir -p artifacts/codec-corpus
build-fuzz/vdoninja-codec-fuzz artifacts/codec-corpus -max_total_time=120 -max_len=65536 -timeout=5 -rss_limit_mb=1024
```

### 3. Ingest a VDO.Ninja stream in OBS

1. Recommended today: use Browser Source or room-based auto-inbound.
2. `VDO.Ninja Source` defaults to a browser-backed viewer. Enable `Use Native Receiver (Experimental)` only if you want to test the native VP9/H.264/HEVC/AV1 video and Opus audio receive path or receive transparency from a compatible VP9 alpha sender.
3. For room automation, use auto-inbound options in plugin settings.

### Transparent Avatars and Alpha Video

Transparent video in OBS requires the plugin's native receiver and a sender that publishes VDO.Ninja's dual-track VP9 alpha workflow. Browser Sources and normal browser viewers stay standard color video; they do not composite this alpha channel.

The tested path is:

```text
Spout2 avatar/graphics app -> Game Capture -> VDO.Ninja -> OBS VDO.Ninja Source
```

Use it like this:

1. In your avatar or graphics app, enable Spout2 output.
   - VTube Studio has been tested with a `VTubeStudioSpout` sender.
2. In [Game Capture](https://github.com/steveseguin/game-capture), choose `Video Source -> Spout2 (avatar apps)`.
3. Select the Spout2 sender, choose any audio source you need, select `VP9`, and enable the OBS alpha workflow.
4. Start publishing from Game Capture and copy the VDO.Ninja view stream ID or view URL.
5. In OBS, add `VDO.Ninja Source`, set the same stream ID/password, and enable `Use Native Receiver (Experimental)`.

Notes:

- VP9 alpha is CPU-heavy, especially with high-resolution avatar senders. If OBS or Game Capture CPU is high, lower the Game Capture output resolution/FPS or bitrate.
- If the Spout sender is not listed in Game Capture, enable Spout output in the avatar app, keep both apps on the same Windows session/GPU where possible, and refresh the sender list.
- Transparency support is for OBS's native receive path. A regular browser viewer of the same stream should still receive normal color video.

## Key Settings

- `Stream ID`: Primary stream identifier.
- `Password`: Uses VDO.Ninja-compatible hashing behavior.
- `Salt`: Optional; leave blank for default `vdo.ninja` or set for self-hosted/domain-specific setups.
- `Signaling Server`: Optional; leave blank for default `wss://wss.vdo.ninja:443`, try `wss://proxywss.rtc.ninja:443` as a fallback, or set custom signaling.
- `Custom ICE Servers`: Optional custom STUN/TURN list. Use `;` to separate entries.
  - Example: `stun:stun.l.google.com:19302; turn:turn.example.com:3478|user|pass`
- `Force TURN`: Use relay-only path for difficult network environments. Requires at least one TURN server entry.
- `Max Viewers`: Upper bound for simultaneous P2P viewers.
- `Packet Duplication (Experimental)`: Optional paced, delayed copies of selected video RTP packets. NACK repair is
  automatic and remains active in every mode, including `Off`.

  | Mode | Protection | Best-effort extra video traffic | Starting guidance |
  | --- | --- | --- | --- |
  | `Off` | NACK repair only | None while the path is clean | Default; use this first |
  | `Low` | Copies keyframe packets | Up to 20% | Isolated loss with limited spare upload |
  | `Medium` | Copies keyframes plus one quarter of delta packets | Up to 50% | Measured random loss after lowering bitrate |
  | `High` | Can copy every video packet once | Up to 100% | Controlled testing with enough capacity to nearly double video traffic |

  Copies are delayed by 15 ms, yield to live media, and expire after 250 ms instead of extending the stream queue. This
  is packet duplication, not negotiated video RED/ULPFEC, FlexFEC, or RTX.
- `Audio RED (Experimental)`: Adds the previous Opus frame to the current packet using negotiated RFC 2198 RED. It is off by default, and each viewer falls back to ordinary Opus unless its SDP answer selects the offered RED mapping.
- `Adaptive Bitrate from REMB (Experimental)`: Dynamically changes supported OBS encoders and RTP pacing from receiver estimates. It is off by default, uses the lowest fresh estimate across every connected viewer, decreases in stages, increases conservatively, and restores the configured encoder bitrate when streaming stops.
- `Minimum Adaptive Bitrate`: Floor used only while adaptive bitrate is enabled.

See [Packet-Loss Protection Reference](docs/packet-loss-protection.md) for NACK/cache behavior, per-viewer fan-out costs,
Audio RED versus Opus FEC, mode selection, native-receiver limitations, and why the plugin does not advertise H.264
RED/ULPFEC.

The VDO.Ninja stream service keeps the effective keyframe interval at two seconds or less unless OBS's advanced `Ignore streaming service setting recommendations` option bypasses service settings. The plugin cannot request an extra IDR for PLI because libobs has no on-demand keyframe API, so an established stream keeps flowing until the next scheduled IDR. Dependent frames are gated only after the publisher knows it lost or partially failed a frame locally.

Default ICE behavior:
- If `Custom ICE Servers` is empty, plugin uses built-in STUN servers (`stun:stun.l.google.com:19302` and `stun:stun.cloudflare.com:3478`).
- No TURN server is added automatically unless you provide one.

### Packet-loss diagnostics

The OBS log writes a rolling `Publish:` summary with keyframe size/cadence, per-peer pacer delay and drops, NACK/cache/repair counts, PLI/FIR, receiver loss/jitter/RTT, REMB, packet-duplication activity, audio RED activity, and audio continuity. Use that evidence before assuming encoder overload and compare it with the viewer's VDO.Ninja/WebRTC statistics.

For a fixed-rate stream that exceeds a viewer's route, lower bitrate or resolution first. Packet duplication and RED can be useful opt-in tools, but they add traffic and do not create capacity on an already saturated route. Adaptive bitrate is the opt-in path intended to react to fresh receiver estimates.

The plugin has no native ULPFEC/FlexFEC generator, and libdatachannel does not provide one in this publisher path.
Advertising payload types without generating and validating repair packets would be misleading. Upstream libwebrtc also
disables H.264 ULPFEC when NACK is enabled because that combination can require retransmitting FEC packets. The plugin
therefore does not offer H.264 RED/ULPFEC until a native generator passes induced-loss recovery tests in supported
browsers. Audio RED is interoperable, paced duplication remains the default-off H.264 protection option, and FlexFEC is
the preferred future H.264 FEC candidate.

## Testing

### Unit tests

```bash
cmake -B build -DBUILD_TESTS=ON -DBUILD_PLUGIN=OFF -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target vdoninja-tests
ctest --test-dir build --output-on-failure
```

### End-to-end (Playwright)

```bash
npm ci
npx playwright install chromium firefox
npm test
```

`npm test` runs five live Chromium scenarios using synthetic media and VDO.Ninja signaling. They cover publish/view playback, viewer reload, concurrent viewers, a special-character password, and advancing VP9 frames identified by the receiver’s codec statistics.

Run `npm run test:e2e:firefox-view` separately for a Chromium publisher and Firefox viewer. For an installed plugin, the [macOS playback check](docs/macos-installer-validation.md) exercises OBS publishing and Chrome playback before and after reload.

Manual OBS test checklist:

- [TESTING_OBS_MANUAL.md](TESTING_OBS_MANUAL.md)

## Build from Source

For a clean-machine setup (dependencies, required paths, and platform-specific commands), use:

- [BUILDING.md](BUILDING.md)

Windows includes a dependency checker script:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-build-requirements-windows.ps1 `
  -ObsSdkPath "D:\deps\obs-sdk" `
  -LibDataChannelPrefix "D:\deps\libdatachannel-install" `
  -Qt6Prefix "D:\deps\obs-deps-qt6"
```

## CI and Releases

- Pushes to `main` run unit, sanitizer and formatting checks, Linux native, Arch and Flatpak package checks, and the documentation deployment workflows.
- Tag pushes matching `v*` run cross-platform build/release packaging.
- Release assets include two native Ubuntu archives, an x86-64 Flatpak bundle, two Windows x64 installer/ZIP pairs, and an Apple silicon macOS installer/ZIP pair. Release CI verifies the macOS installer signature and notarization before upload.
- Both tag-triggered and manually dispatched release builds fail up front if any required macOS signing or notarization secret is missing; the workflow never publishes an unsigned macOS fallback.
- Use `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\release.ps1 -Action status` to inspect release readiness.
- Supported staged flow: `status` -> `prepare` -> `verify` -> `cut`.
- `prepare` promotes `CHANGELOG.md` and aligns version files for the target release; `verify` runs the release checks against that prepared version; `cut` repeats the full path, then commits/tags/pushes.
- Use `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\release.ps1 -Action cut -Bump patch -Push` to align version files, promote `CHANGELOG.md`, run release checks, commit, tag, and push in one supported flow.
- The release script owns `CMakeLists.txt`, `src/plugin-main.h`, `package.json`, `package-lock.json`, and `CHANGELOG.md`; tag CI now rejects mismatches instead of building a broken release.
- Before tagging, sync signing secrets with `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\sync-release-secrets-windows.ps1`.
- Optional nightly live internet e2e matrix is in `.github/workflows/live-e2e.yml`.

## Trust and Security

- Releases include `checksums.txt` for SHA-256 verification.
- See [SECURITY_AND_TRUST.md](SECURITY_AND_TRUST.md) for signing status and verification guidance.

## Project Layout

- `src/`: plugin implementation (`vdoninja-output`, `vdoninja-source`, signaling, peer manager, data channel)
- `tests/`: GoogleTest suites and stubs
- `tests/e2e/`: Playwright end-to-end specs
- `data/locale/`: localization files
- `.github/workflows/`: CI/build/pages pipelines

## License

Licensed under **AGPL-3.0-only**.

- [LICENSE](LICENSE)
- [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)
- [RELEASE_COMPLIANCE.md](RELEASE_COMPLIANCE.md)
- [SECURITY_AND_TRUST.md](SECURITY_AND_TRUST.md)
