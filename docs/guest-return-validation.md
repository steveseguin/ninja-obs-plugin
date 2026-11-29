# Independent guest return validation

The Guest Return tab owns a separate `vdoninja_output`, service, H.264 encoder, and Opus encoder. Its video encoder takes OBS Program by default or a private view of the selected source or scene. Its audio encoder binds the selected OBS mixer to encoded slot zero. Remote control and automatic inbound-source creation remain disabled on this output.

The return stops before profile or scene-collection changes and during dock shutdown. Hiding the dock does not stop it. A stop requested before signaling connects also completes libobs's stop sequence; otherwise releasing a connecting output can wait indefinitely.

## Automated checks

The normal tests-only build includes `vdoninja-guest-return-tests`. Its OBS stubs exercise mixer tracks 1–6, encoder ownership, cancellation before capture, repeated stop, active-session identity, synchronous resource failures, asynchronous errors and restart, invalid configuration, and clearing errors for a new profile. Source-selection tests also check view ownership, cleanup on partial startup, UUID lookup, and returning to program. The full suite passed 807 tests on November 29, 2026.

```sh
cmake --build build-installer-release-tests --config Release --target vdoninja-tests
ctest --test-dir build-installer-release-tests -C Release --output-on-failure
```

## Source selection on Windows, 2026-11-29

Portable OBS 32.2.2 loaded the locally built plugin. A Chrome VDO.Ninja viewer decoded the independent H.264 return at 1280×720 while OBS recorded program. The source, scene, and program checks passed with both x264 and NVIDIA NVENC.

- Selecting a 256×256 red color source sent a centered red square with black sides. Viewer pixels and advancing frame counts confirmed the square stayed on screen across a blue-to-green program cut and a source rename.
- Removing the source stopped Guest Return, displayed the unavailable-source message, and disabled Start until another selection was made. The main recording stayed active.
- Selecting an off-program scene produced its yellow background at the viewer. Switching back to **OBS Program** showed green and followed the next cut to blue.
- Restarting OBS restored the selected scene. Starting the return sent that scene while program was showing a different one.
- A looping Media Source configured to close when inactive alternated between red and white at the viewer while off program. Its 700 Hz tone was absent from the program recording during this interval and measured −16 dBFS after cutting the clip onto program.

## Two rooms on OBS 33.0.3, 2026-11-29

One verified portable Windows OBS instance sent program to room A and an off-program, looping Media Source to room B. Two simultaneous Chrome viewers decoded 1280×720 video. A cut changed room A from green to blue while room B continued showing the clip. Renaming the clip and creating a different source under its original name preserved the selection. Removing the selected clip stopped only room B. Changing scene collections stopped the return and switching back restored the saved scene selection.

The program viewer received the 440 Hz tone on track 1, and the return viewer received the 1200 Hz tone on track 6. Each viewer's unwanted program, return, or clip tones were at least 80 dB below the intended tone. A separate run sent program to a local RTMP receiver while Guest Return used WebRTC. The RTMP recording contained the blue-to-green cut and track 1 audio. Either output could stop while the other continued.

Repeating the test on Windows OBS 32.0.4 with the packaged legacy DLL also passed, including both rooms, independent audio, source removal, scene-collection changes, and clean shutdown.

## Camera and Flatpak source checks, 2026-11-29

On Windows OBS 33.0.2, an off-program Video Capture Device used OBS Virtual Camera as its DirectShow input. The device was set to deactivate when hidden. The remote viewer decoded a red square at 640×360 and 14.97 fps, then saw it change to yellow during a Studio Mode cut. Four rapid return starts and stops released the capture device while Virtual Camera kept running.

On the OBS 33.0.3 Flatpak, the packaged extension loaded from the app's plugin mount. Selecting an off-program 256×256 color source in the dock produced a centered red square and black sides at a Linux Chromium viewer. The square changed to yellow after a program cut and the 1280×720 video continued advancing. Deleting the source disabled the return controls, and OBS exited cleanly.

## Windows runtime check, 2026-10-18

Used an isolated portable OBS 32.2.2 instance and verified that its loaded module path pointed to the locally built DLL. Tested x264 and NVIDIA NVENC H.264, then repeated the NVENC run using a clean checkout of the committed guest-return change. The normal stream used H.264/AAC on track 1 and sent to a local RTMP receiver; no public streaming account was used. A real Chromium VDO.Ninja guest published synthetic camera/microphone media and received the return in the same page.

Four distinct tones represented the host (300 Hz), guest (600 Hz), music (900 Hz), and clip (1200 Hz). The guest tone entered OBS through a VDO.Ninja Source; the other tones were OBS media sources.

- Including all four sources on return track 2 made all four tones measurable at the guest.
- Excluding only the guest from track 2 reduced its returned tone by approximately 50 dB in the clean-checkout run. The other tones changed by less than 1 dB. The local RTMP recording still contained the guest.
- Re-including the guest restored its tone. Muting and restoring the clip affected the return as expected.
- Full program video decoded at the guest while the main stream ran. Either output could start first.
- Stopping the return left the main stream and recording active. Restarting the return reconnected the guest; stopping the main stream left the return playing.
- Hiding the dock left the return active. Scene-collection and profile changes released it. Profile-specific identities and the main stream service were preserved.
- Five quick start/stop cycles completed, the copied viewer link matched the active return, and OBS exited while the return was active without hanging.

The Guest Return tab was inspected at a narrow dock width with its settings disabled while running. A deliberately missing encoder showed an error without creating an output; selecting x264 allowed a successful retry. Switching profiles cleared the prior error.

These checks cover one manually configured return mix on Windows. macOS/Linux runtime behavior and separate mixes for multiple guests are outside this validation. The feature does not change the release SDK baseline or add automatic source routing.
