// Exercise an actual OBS frontend, released VDO.Ninja module and Chrome receiver.
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const path = require('node:path');
const { ObsWebSocketClient } = require('./obs-websocket-vdoninja-source-check.cjs');
const { checkCodecBrowsers } = require('./codec-browser-check.cjs');

async function main() {
  const work = path.resolve(process.argv[2]);
  const obs = new ObsWebSocketClient('ws://127.0.0.1:4455');
  const stream = randomUUID().replaceAll('-', '');
  let started = false;
  try {
    await obs.connect();
    const version = await obs.request('GetVersion');
    assert.equal(version.obsVersion, process.env.OBS_VERSION);
    const { currentProgramSceneName } = await obs.request('GetCurrentProgramScene');
    assert.equal(currentProgramSceneName, 'Test');
    const { inputs } = await obs.request('GetInputList');
    assert.deepEqual(inputs, [], 'Expected the isolated fixture with no capture devices');
    await obs.request('CreateInput', {sceneName: 'Test', inputName: 'Color patches and tone', inputKind: 'ffmpeg_source',
      inputSettings: {is_local_file: true, looping: true, local_file: path.join(work, 'fixture.mkv')}, sceneItemEnabled: true});
    await obs.request('SetStreamServiceSettings', {streamServiceType: 'vdoninja_service',
      streamServiceSettings: {stream_id: stream, password: 'false', auto_inbound_enabled: false, enable_remote: false}});
    await obs.request('StartStream');
    started = true;
    const [result] = await checkCodecBrowsers(stream, {codec: 'H264', fps: 30, headed: true}, work, obs);
    console.log(JSON.stringify({obs: version.obsVersion, browser: result.version,
      phases: result.phases.map(({phase, metrics}) => ({phase, ...metrics}))}, null, 2));
    assert(result.ok, result.error);
    for (const {metrics, obsAfter} of result.phases) {
      assert(obsAfter.output.outputActive);
      assert.equal(metrics.width, 640);
      assert.equal(metrics.height, 360);
      assert.equal(metrics.audioCodec.toLowerCase(), 'audio/opus');
    }
  } finally {
    try {
      if (started) await obs.request('StopStream');
    } finally {
      await obs.close();
    }
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
