# Build Requirements and From-Scratch Setup

This guide is for building the plugin from a fresh clone on a new machine.

## What You Need

Plugin builds (`BUILD_PLUGIN=ON`) require:

1. CMake 3.16 or newer and a C++ compiler with C++17 support (C++20 on MSVC)
2. OBS SDK headers and libraries
3. `libdatachannel` CMake package (or equivalent install prefix)
4. Qt Widgets development files (Qt6 preferred, Qt5 fallback)
5. FFmpeg development libraries (`avcodec`, `avutil`, `swscale`, `swresample`)
6. OpenSSL development libraries
7. libcurl development files (included in the OBS dependency bundles)

Unit tests only (`BUILD_PLUGIN=OFF`) do not require OBS SDK, Qt, or `libdatachannel`.

Release builds use libdatachannel **v0.20.2** with the bundled relay-policy, TCP send-lock and poll-callback fixes.
After initializing its submodules, run
`python scripts/patch-libdatachannel-relay.py PATH_TO_LIBDATACHANNEL` from this repo.
Rebuild both libjuice and libdatachannel from clean objects: the patch changes their
private shared struct layout. Do not mix patched headers with unpatched libraries.
The release workflows and source installers apply this patch automatically.
An arbitrary system libdatachannel is not qualified for Force TURN. The bundled
libjuice backend supports UDP TURN; TCP/TLS-only relay networks remain unsupported.

## Quick Test-Only Build

```bash
cmake -B build -DBUILD_TESTS=ON -DBUILD_PLUGIN=OFF -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target vdoninja-tests
ctest --test-dir build --output-on-failure
```

To include the asynchronous update-check tests, install Qt Core/Network and libcurl development
files and also configure with `-DBUILD_UPDATE_CHECK_TESTS=ON`. Build all configured targets with `cmake --build build`, then run CTest. CI runs these tests with
simulated responses and real libcurl requests through a local fault-injection proxy,
including prereleases, failures, timeouts, caching, and shutdown.

## Windows (Recommended From Scratch Flow)

### 1. Install tools

Install:

1. Visual Studio 2022 Build Tools (MSVC + Windows SDK + CMake/Ninja support)
2. CMake
3. Git and Python 3 for the pinned dependency patch
4. Node.js 22 for browser diagnostics and Playwright E2E

### 2. Prepare dependency folders

Use any layout you want. Example:

- `D:\deps\obs-sdk`
- `D:\deps\libdatachannel-install`
- `D:\deps\obs-deps-qt6`

### 3. Install OBS SDK and Qt deps

Provide:

1. OBS SDK path with `include/obs/obs-module.h` and `lib/obs.lib`
2. Qt6 path containing `lib/cmake/Qt6/Qt6Config.cmake` (or pass that folder directly as `Qt6_DIR`)
3. FFmpeg headers/libraries available through `CMAKE_PREFIX_PATH` (the OBS Windows dependency bundle already includes them)

### 4. Build the static Windows WebRTC dependency

Use the Windows **Build libdatachannel** step in the [release workflow](.github/workflows/build.yml) for the library build and CMake package setup. It builds the `datachannel-static` target with OpenSSL and libjuice, stages its transitive libraries, and exports `RTC_STATIC` for consumers. Use the headers from that same patched checkout. The primary Windows build uses OBS SDK 32.2.0 and the legacy build uses 32.0.4.

To prepare the source from the plugin repository root:

```powershell
git clone --recursive --branch v0.20.2 https://github.com/paullouisageneau/libdatachannel.git D:\deps\libdatachannel
python scripts/patch-libdatachannel-relay.py D:\deps\libdatachannel
```

The paths below assume the generated static CMake package is available under `D:\deps\libdatachannel-install`. Substitute your staging directory if you used the workflow’s `local-libdatachannel` path.

### 5. Verify your dependency paths

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-build-requirements-windows.ps1 `
  -ObsSdkPath "D:\deps\obs-sdk" `
  -LibDataChannelPrefix "D:\deps\libdatachannel-install" `
  -Qt6Prefix "D:\deps\obs-deps-qt6"
```

### 6. Configure and build plugin

```powershell
cmake -S . -B build-plugin -G "Visual Studio 17 2022" -A x64 `
  -DBUILD_PLUGIN=ON `
  -DBUILD_TESTS=OFF `
  -DCMAKE_BUILD_TYPE=Release `
  -DOBS_SDK_PATH="D:/deps/obs-sdk" `
  -DCMAKE_PREFIX_PATH="D:/deps/libdatachannel-install;D:/deps/obs-deps-qt6" `
  -DQt6_DIR="D:/deps/obs-deps-qt6/lib/cmake/Qt6"

cmake --build build-plugin --config Release
cmake --install build-plugin --config Release --prefix install
```

## Linux Build Notes

You need:

1. C++ compiler + CMake
2. OBS development package (`libobs` and frontend headers)
3. Qt Widgets development package
4. `libdatachannel` package or custom install prefix
5. FFmpeg development packages (`libavcodec`, `libavutil`, `libswscale`, `libswresample`)
6. OpenSSL development package
7. libcurl development package (`libcurl4-openssl-dev` on Debian/Ubuntu)

If your distro packages all dependencies, plugin build is typically:

```bash
cmake -S . -B build-plugin -DBUILD_PLUGIN=ON -DBUILD_TESTS=OFF -DCMAKE_BUILD_TYPE=Release
cmake --build build-plugin
cmake --install build-plugin --prefix install
```

If dependencies are in non-standard paths, pass them via `CMAKE_PREFIX_PATH`.

## macOS Build Notes

You need:

1. Xcode command line tools
2. OBS SDK/framework path
3. Qt Widgets dev files
4. `libdatachannel` install prefix
5. FFmpeg
6. OpenSSL
7. libcurl headers and library (provided by the macOS SDK or OBS dependency bundle)

If not in default lookup paths, pass `OBS_SDK_PATH` and `CMAKE_PREFIX_PATH`.

## VP9 Alpha Publisher Test Tool

`vp9-alpha-publisher` is a standalone CLI that connects to VDO.Ninja signaling as a
publisher and sends two VP9 video tracks (primary YUV + alpha-as-Y) so you can
validate the native receiver's alpha decode path end-to-end.

It requires the same dependencies as the plugin (libdatachannel static lib + FFmpeg).
Add `-DBUILD_PUBLISHER_TOOL=ON` alongside `-DBUILD_PLUGIN=ON`:

```powershell
cmake -S . -B build-plugin -G "Visual Studio 17 2022" -A x64 `
  -DBUILD_PLUGIN=ON `
  -DBUILD_PUBLISHER_TOOL=ON `
  -DCMAKE_PREFIX_PATH="..." `
  ...

cmake --build build-plugin --config Release --target vp9-alpha-publisher
```

Usage:
```
vp9-alpha-publisher --stream-id <id> [--password <pwd>]
                    [--wss wss://wss.vdo.ninja]
                    [--width 320] [--height 240] [--fps 30]
```

The tool generates an animated test pattern where a moving circle is fully opaque and
the background is 50% transparent. Open the stream in OBS with the native receiver
enabled — the background should be transparent in BGRA output.

## Troubleshooting

For the validated OBS 32.x Windows troubleshooting and fallback validation note from `2026-03-21`, see
[`docs/windows-obs32-build-and-validation.md`](docs/windows-obs32-build-and-validation.md).

### `Qt5Config.cmake` / `Qt6Config.cmake` not found

Set `Qt6_DIR` explicitly and include your Qt prefix in `CMAKE_PREFIX_PATH`.

### `libdatachannel not found`

Install `libdatachannel` and pass its prefix through `CMAKE_PREFIX_PATH`.

### `FFmpeg development libraries are required`

Install FFmpeg dev packages and make sure their headers/libraries are reachable through `CMAKE_PREFIX_PATH` or your
system package configuration.

### `OBS SDK not found`

Set `OBS_SDK_PATH` to the SDK root with `include` and `lib`.

### `obsconfig.h` or `pthread.h` not found when using a local OBS source/build tree on Windows

If you are building against a local OBS checkout instead of a packaged SDK, also add:

- the generated config include directory containing `obsconfig.h`
- the OBS `w32-pthreads` directory containing `pthread.h`

On Steve's Windows machine these were:

- `C:\Users\steve\Code\obs-studio\build_x64\config`
- `C:\Users\steve\Code\obs-studio\deps\w32-pthreads`

The validated local commands are captured in
[`docs/windows-obs32-build-and-validation.md`](docs/windows-obs32-build-and-validation.md).

### Windows build succeeds, but OBS cannot load the plugin

Check the DLL with `dumpbin /dependents`. For `avcodec`, `avutil`, `swscale` and `swresample` respectively, the primary OBS 32.2.x/33.0.x build imports versions **62/60/9/6**. The legacy OBS 32.0.x/32.1.x build imports **61/59/8/5**. A dependency on `datachannel.dll` indicates a shared-library build.

### `rtc::PeerConnection::setLocalDescription` unresolved symbol on Windows

Do not mix libdatachannel headers and libraries from different installs. Keep the header include path and the linked
library from the same libdatachannel build family, then rebuild with `--clean-first`.

### It worked before, now it fails after cleaning build folders

Old `CMakeCache.txt` may have contained machine-specific paths. Reconfigure with explicit paths above.
