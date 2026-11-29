// Exercise an actual OBS frontend, released VDO.Ninja module and Chrome receiver.
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const path = require('node:path');
const { ObsWebSocketClient } = require('./obs-websocket-vdoninja-source-check.cjs');
const { checkCodecBrowsers } = require('./codec-browser-check.cjs');

async function sampleRenderer(obs) {
  const before = await obs.request('GetStats');
  await new Promise(resolve => setTimeout(resolve, 8000));
  const after = await obs.request('GetStats');
  return {frames: after.renderTotalFrames-before.renderTotalFrames,
    renderMissed: after.renderSkippedFrames-before.renderSkippedFrames,
    outputSkipped: after.outputSkippedFrames-before.outputSkippedFrames,
    activeFps: after.activeFps, averageFrameRenderTimeMs: after.averageFrameRenderTime};
}

async function main() {
  const work = path.resolve(process.argv[2]);
  const obs = new ObsWebSocketClient('ws://127.0.0.1:4455');
  const stream = randomUUID().replaceAll('-', '');
  const fps = Number(process.env.PLAYBACK_FPS);
  let started = false;
  try {
    await obs.connect();
    const version = await obs.request('GetVersion');
    assert.equal(version.obsVersion, process.env.OBS_VERSION);
    const video = await obs.request('GetVideoSettings');
    assert.equal(video.fpsNumerator/video.fpsDenominator, fps);
    const stock = process.argv.includes('--stock');
    const { inputKinds } = await obs.request('GetInputKindList');
    assert.equal(inputKinds.some(kind => kind.startsWith('vdoninja_')), !stock);
    assert.equal((await obs.request('GetProfileList')).currentProfileName, 'Playback');
    const { currentProgramSceneName } = await obs.request('GetCurrentProgramScene');
    // OBS creates its own first-run collection. Remove any default capture
    // devices in this disposable profile before connecting a viewer.
    const { inputs } = await obs.request('GetInputList');
    for (const {inputName} of inputs) await obs.request('RemoveInput', {inputName});
    await obs.request('CreateInput', {sceneName: currentProgramSceneName, inputName: 'Color patches and tone', inputKind: 'ffmpeg_source',
      inputSettings: {is_local_file: true, looping: true, local_file: path.join(work, 'fixture.mkv')}, sceneItemEnabled: true});
    if (stock) {
      console.log('Stock OBS rendering fixture with only bundled plugins', await sampleRenderer(obs));
      await obs.request('RemoveInput', {inputName: 'Color patches and tone'});
      return;
    }
    console.log('OBS rendering fixture before publishing', await sampleRenderer(obs));
    await obs.request('SetStreamServiceSettings', {streamServiceType: 'vdoninja_service',
      streamServiceSettings: {stream_id: stream, password: 'false', auto_inbound_enabled: false, enable_remote: false}});
    await obs.request('StartStream');
    started = true;
    console.log('OBS publishing before opening Chrome', await sampleRenderer(obs));
    const [result] = await checkCodecBrowsers(stream, {codec: 'H264', fps, headed: true}, work, obs);
    console.log(JSON.stringify({obs: version.obsVersion, browser: result.version,
      phases: result.phases.map(({phase, metrics}) => ({phase, ...metrics}))}, null, 2));
    assert(result.ok, result.error);
    for (const {metrics, obsAfter} of result.phases) {
      assert(obsAfter.output.outputActive);
      assert.equal(metrics.width, 640);
      assert.equal(metrics.height, 360);
      assert.equal(metrics.audioCodec.toLowerCase(), 'audio/opus');
    }
    const audio = await obs.request('GetProfileParameter', {parameterCategory: 'SimpleOutput', parameterName: 'StreamAudioEncoder'});
    assert.equal(audio.parameterValue, 'opus', 'OBS Simple Output must persist the codec name');
  } finally {
    try {
      if (started) await obs.request('StopStream');
    } finally {
      await obs.close();
    }
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
