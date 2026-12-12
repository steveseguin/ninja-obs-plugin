# OBS Plugin for VDO.Ninja - Quick Start

This guide is for first use after plugin installation.
For install/update steps, see `INSTALL.md`.

Web quick start (recommended): `https://steveseguin.github.io/ninja-obs-plugin/#quick-start`

## 1) Confirm plugin loaded in OBS

After installation, restart OBS and check:

- `Add Source` includes: `VDO.Ninja Source`
- `Settings -> Stream` includes service: `VDO.Ninja`
- `Tools` menu includes: `VDO.Ninja Studio`

If any of these entries is missing, reinstall and confirm plugin/data paths from `INSTALL.md`.

## 2) Publish your first stream

1. In `Settings -> Stream`, set service to `VDO.Ninja`.
2. Keep `Server` at default unless you use a custom signaling host.
3. Open `Tools -> VDO.Ninja Studio -> Publish`. Choose a stream ID and add a password or room if needed.
4. Click `Start Streaming` in OBS or `Go Live` in Studio. Both use the saved session settings.
5. Click `Copy Viewer Link` and share it with viewers. Use `Copy Push Link` only for someone who will publish under that stream ID.

OBS saves the stream ID with your profile. To switch rooms, stop streaming and change `Room ID` and `Password`. Clear `Room ID` to publish without joining a room. You can stay in the room and turn off `Auto-add room feeds to scene` to stop adding incoming feeds.

You can also enter a stream ID, a URL or a compact key in `Settings -> Stream -> Stream Key`. While stopped, Studio uses the latest OBS settings when you edit a field or copy a link. While live, the viewer and push links use the running session.

```text
https://vdo.ninja/?push=mytest123&password=secret&room=myroom&salt=vdo.ninja&wss=wss://wss.vdo.ninja:443
mytest123|secret|myroom|vdo.ninja|wss://wss.vdo.ninja:443
```

For ICQ/CQP/CRF or custom bitrates, use `Settings -> Output -> Advanced -> Streaming`. Simple Output uses CBR. The plugin preserves the encoder's rate control and does not impose a 6000 or 12000 kbps encoder limit. It disables B-frames, including conflicting NVENC custom options, and bounds the keyframe interval to two seconds for browser playback. Quality modes vary their bitrate with the content, and REMB adaptation is disabled for those modes. Choose quality settings that fit the viewers' connections.

If recording uses the streaming encoder, start VDO.Ninja streaming before recording. An already-running shared encoder without compatible settings must finish recording before streaming can start; OBS displays instructions and leaves that recording running.

A viewer URL's `&bitrate=12000` does not reconfigure the OBS encoder. The fallback signaling server also does not change encoder settings.

To choose local publishing ports, expand `Advanced Settings` in the Studio dock and set `Local UDP ports`:

- `Auto` (or blank): keep normal port allocation, the default.
- `50000`: use that one local UDP port.
- `50000-50100`: choose available ports within that inclusive range.

Use a range for multiple viewers: each peer connection needs an available local UDP port. A single port supports one simultaneous peer; another connection must wait until that socket is released. The setting is saved per OBS profile and applies on the next stream start through either start button. It is also available in the native VDO.Ninja service's advanced properties and the legacy Control Center. Invalid values prevent publishing instead of falling back to other ports.

This controls the plugin publisher's local UDP sockets. It does not set browser-source ports, the viewer's ports, the router's external mapping, or the relay server's ports. Port forwarding is normally unnecessary, and choosing a range does not guarantee a direct connection. If you intentionally maintain router/firewall rules, match them to the chosen local range. If the port/range is occupied or exhausted, that viewer connection fails instead of allocating outside it.

`Go Live` selects VDO.Ninja as your main OBS streaming destination and preserves its advanced service settings. To keep another destination selected, use [Guest Return](#guest-return-alongside-a-public-stream).

Activating VDO.Ninja selects Opus for streaming audio. In a saved OBS profile, Simple Output stores the codec name `opus` and Advanced Output stores the installed Opus encoder ID.

The Studio dock also provides generated links and runtime peer stats.

Viewer link pattern:

- No password: `https://vdo.ninja/?view=mytest123`
- With password: `https://vdo.ninja/?view=mytest123&password=yourpass`
- Room view: `https://vdo.ninja/?view=mytest123&room=myroom&solo`
- Room view with password: `https://vdo.ninja/?view=mytest123&room=myroom&solo&password=yourpass`

## Guest return alongside a public stream

In **Tools -> VDO.Ninja Studio**, **Publish** sends your OBS program and follows your scene changes. **Guest Return** sends a second feed with its own audio track. Under **Video source**, choose **OBS Program** to follow the same scene changes, or select a source or scene to keep it on the return. An individual source is centered and fitted to the canvas.

For example, use **Publish** for room A. In **Guest Return**, enter room B and a different stream ID, then select your game capture. Room A follows your show while room B stays on the game. For game audio only, assign just the game audio to a spare track in **Advanced Audio Properties** and select that track under **Return audio track**.

To send a guest the program while OBS streams to YouTube or another destination, set up the guest's mix as follows.

1. Add the guest as a VDO.Ninja Source and include it in the program scene.
2. In **Advanced Audio Properties**, put the host, guest, music, and clips on track 1 for the public broadcast. Put the host, music, and clips on track 2, leaving the guest unchecked on track 2.
3. In **Guest Return**, choose track 2, a separate stream ID, and an H.264 encoder. The default return bitrate is 2500 kbps. The return uses its own video encoder and Opus audio encoder, so allow for the extra encoding load.
4. Click **Start return**. The status below the buttons shows the video source, audio track and connected viewer count once the return is live. Click **Copy return viewer link**. Start the public stream using OBS's normal **Start Streaming** button. Either output can be started first or stopped independently.
5. Give the guest the return viewer link. To publish their camera and watch the return in one VDO.Ninja page, use a link such as `https://vdo.ninja/?push=GUEST_ID&view=RETURN_ID&password=YOUR_PASSWORD`, using the same password for these two feeds. Use `GUEST_ID` in the OBS source and `RETURN_ID` in Guest Return. Headphones prevent the return audio from reaching their microphone.

If the return stutters, open **Help → Log Files → View Current Log** and search for `[VDO.Ninja] Guest Return:` to see its encoded frame rate, bitrate and dropped frames. The main VDO.Ninja stream reports its own counters under `[VDO.Ninja] Publish:`. Lowering **Return size** or **Return frame rate** reduces the return encoder’s workload. Each additional viewer also uses upload bandwidth.

The selected return track is a manual mix-minus: it excludes whichever sources you uncheck on that track. It does not automatically detect guests or create separate mixes for multiple guests. Settings are saved per OBS profile. Changing profiles or scene collections stops the return; start it again when ready. Hiding the dock keeps it running. Guest Return has its own **Advanced connection settings** for signaling, salt, custom STUN/TURN, and Force TURN; it does not inherit OBS's main streaming service settings. Leave these blank for defaults. Force TURN requires a TURN server entry. Copied links include custom signaling and salt, but do not include relay credentials.

The dock's original **Go Live** and **Stop** buttons still control OBS's main stream. Use the buttons inside **Guest Return** for the independent return. Stop the return before choosing a different video source. Renaming a selected source preserves the selection. Deleting it stops the return and prompts you to choose another source.

### Return the OBS program to a group room

1. Keep OBS's normal streaming service set to your public destination. Open the room's browser director and bring the individual guests into OBS using their separate viewer sources.
2. In **Guest Return**, enter the same **Room ID** and **Password** as the director, and use a separate **Stream ID** for the program return.
3. In **Advanced Audio Properties**, include all guests on public track 1, and exclude **every guest microphone** on return track 2. Include shared clips and music on both. Include the host on track 2 only if guests do not already hear the host through the director browser. Avoid capturing the room's playback again through desktop audio.
4. Select return track 2 and an H.264 encoder. Set **Max Viewers** to cover guests, director previews, and other monitors. The default is 10, adjustable from 1 to 50; increasing it also requires more upload capacity. At 2500 kbps video plus 128 kbps audio, eight viewers need about 21 Mbps before overhead, in addition to the public stream.
5. Click **Copy room guest invite** and send that link to participating guests. It is available once a stream ID and room ID are entered, even before starting. The link uses `room=ROOM_ID&broadcast=RETURN_ID` with the matching password. Each guest gets their own publishing identity. Plain `&broadcast` selects the browser director instead.
6. Click **Start return**. Guests open the copied invitation, choose **Join Room with Camera**, select devices, and click **START**. They see OBS's program and hear its selected track, while hearing each other directly through the room. Use headphones. Existing guests should rejoin using the new invitation.
7. Start the public stream with OBS's normal **Start Streaming** button. The return status shows connected viewers and the configured limit. Either output can stop independently.

**Copy return viewer link** is for a monitor that only watches the return. It is different from the participating-guest invitation. Do not add the return itself back into the OBS program. The shared return cannot give everyone the exact public audio mix without also returning their own voices; keep the direct room conversation and exclude guest microphones from the return.

For a short walkthrough, use the [visual host guide](https://steveseguin.github.io/ninja-obs-plugin/guest-return.html). See [room validation](https://github.com/steveseguin/ninja-obs-plugin/blob/main/docs/guest-return-room-validation.md) for the tested scope and screenshot evidence.

## 3) Ingest a VDO.Ninja stream in OBS

1. Recommended today: use Browser Source or room-based auto-inbound.
2. `VDO.Ninja Source` defaults to a browser-backed viewer. Enable `Use Native Receiver (Experimental)` for native H.264, VP9, HEVC or AV1 video with Opus audio. This mode also handles compatible dual-track VP9 alpha and six-channel `multiopus` senders.
3. Confirm video/audio appears in preview/program.

For six-channel audio reception, see the [native 5.1 audio guide](https://steveseguin.github.io/ninja-obs-plugin/six-channel-audio.html). Use a compatible six-channel `multiopus` sender, enable **Use Native Receiver (Experimental)** on the VDO.Ninja Source, and select **5.1** in OBS audio settings to preserve all six channels. A stereo OBS profile downmixes them. This is one multichannel source, not six separate mixer sources or recording tracks.

## 4) Transparent avatars and alpha video

For transparent avatars or graphics, use Game Capture as the VDO.Ninja publisher and this OBS plugin as the native receiver:

```text
Spout2 avatar/graphics app -> Game Capture -> VDO.Ninja -> OBS VDO.Ninja Source
```

1. Enable Spout2 output in the avatar or graphics app. VTube Studio has been tested.
2. In Game Capture, choose `Video Source -> Spout2 (avatar apps)`.
3. Select the Spout2 sender, choose the audio source you want, select `VP9`, and enable the OBS alpha workflow.
4. Start publishing from Game Capture.
5. In OBS, add `VDO.Ninja Source`, enter the matching stream ID/password, and enable `Use Native Receiver (Experimental)`.

Browser Sources and normal browser viewers do not composite the alpha track; they receive standard color video. VP9 alpha is CPU-heavy, so lower Game Capture resolution/FPS if CPU usage or dropped frames become a problem.

## 5) Recommended first validation pass

- Open two viewer tabs to verify multi-viewer behavior.
- Refresh a viewer page and confirm playback resumes.
- Try one run with password and one run without.
- If using rooms, test `room + scene + view` links for room workflows.
- If using transparency, confirm OBS receives the stream through `VDO.Ninja Source` with `Use Native Receiver (Experimental)` enabled.

## 6) Useful advanced options

For the main publisher, use the OBS **Server** field for custom signaling or include signaling and salt in the stream key shown in step 2. Advanced service properties include the options below. If your OBS Stream settings only show the service, server and stream key, automation can set the remaining properties through obs-websocket’s `SetStreamServiceSettings` with service type `vdoninja_service`. [Example publish check](https://github.com/steveseguin/ninja-obs-plugin/blob/main/scripts/obs-websocket-vdoninja-publish-check.cjs)

- `Salt` (optional; blank uses default `vdo.ninja`) for compatibility/self-hosting needs
- Custom signaling WebSocket URL (optional; blank uses default `wss://wss.vdo.ninja:443`)
- Custom STUN/TURN servers (use `;` to separate multiple entries)
- Force TURN for difficult NAT/network paths (requires a TURN server entry)

Default ICE behavior:
- Empty custom ICE field uses built-in STUN (`stun:stun.l.google.com:19302`, `stun:stun.cloudflare.com:3478`)
- TURN is not auto-added; provide your own TURN server if needed

## 7) Troubleshooting basics

- Restart OBS after install/update.
- Verify stream ID/password exactly match viewer URL.
- For transparency, verify Game Capture can see the Spout2 sender and is publishing with VP9 plus OBS alpha workflow enabled.
- Check OBS logs and VDO.Ninja stats for packet loss/RTT.
- Use `INSTALL.md` for reinstall/uninstall paths.
- If using portable OBS from terminal, launch `obs64.exe` from `bin\64bit` (wrong working directory can trigger `Failed to load theme`).

## FAQ

Q: `Go Live` vs `Start Streaming` - are they different?  
A: No. In this plugin, `Go Live` in `Tools -> VDO.Ninja Studio` triggers the same OBS stream start/stop pipeline as `Start Streaming`.

Q: Can I stream to VDO.Ninja and another destination at the same time?  
A: Yes. Keep your public destination in OBS and use **VDO.Ninja Studio → Guest Return** to send the program, a scene, or a source to VDO.Ninja with its own audio track. **Go Live** on the Publish tab uses the main OBS stream slot. [Set up Guest Return](#guest-return-alongside-a-public-stream)

Q: Where are Linux/macOS install steps?  
A: See `INSTALL.md`:
- Linux: [INSTALL.md#install-linux](INSTALL.md#install-linux)
- macOS: [INSTALL.md#install-macos](INSTALL.md#install-macos)

Additional docs:

- `README.md`
- `TESTING_OBS_MANUAL.md`
- `SECURITY_AND_TRUST.md`

Visual guides: [Host setup](https://steveseguin.github.io/ninja-obs-plugin/guest-return.html) | [Guest joining](https://steveseguin.github.io/ninja-obs-plugin/guest-return-join.html) | [Pre-show check](https://steveseguin.github.io/ninja-obs-plugin/guest-return-rehearsal.html).
