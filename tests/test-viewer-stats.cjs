const test = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const { collectSnapshot } = require('../scripts/browserstack-vdoninja-viewer-check.cjs');
const { collectViewerSnapshot, viewerParametersFromEnvironment, fixedViewerBufferMs } = require('../scripts/obs-websocket-vdoninja-publish-check.cjs');
async function snapshot(pair) {
  const stats = new Map([
    ['transport', { id:'transport', type:'transport', selectedCandidatePairId:'pair' }],
    ['pair', { id:'pair', type:'candidate-pair', state:'succeeded', localCandidateId:'local',
      remoteCandidateId:'remote', ...pair }],
    ['older', { id: 'older', type: 'candidate-pair', state: 'succeeded', nominated: true }],
    ['local', { id:'local', type:'local-candidate', candidateType:'relay', protocol:'udp' }],
    ['remote', { id:'remote', type:'remote-candidate', candidateType:'relay', protocol:'udp' }],
    ['video', {id:'video',type:'inbound-rtp',kind:'video',jitterBufferDelay:1.5,
      jitterBufferEmittedCount:30,totalDecodeTime:0.1,framesDecoded:30}],
  ]);
  return collectViewerSnapshot({ evaluate: fn => vm.runInNewContext(`(${fn.toString()})()`, {
    window:{ session:{rpcs:{retired:null,peer:{inboundAudioPipeline:{audio:{delayNode:{delayTime:{value:0.025}}},retired:null}}}},
      __pcList:[{ connectionState:'connected', getStats:async () => stats,
      getReceivers:() => [{track:{kind:'video'}, jitterBufferTarget:0}] }] },
    document:{ querySelectorAll:() => [], title:'test', body:null }, location:{ href:'http://localhost/' },
  }) });
}
test('transport-selected relay is recognized without optional pair flags', async () => {
  const result = await snapshot({ selected:false, nominated:false });
  assert.equal(result.pcStats[0].selectedCandidatePairs.length,1);
  assert.equal(result.pcStats[0].selectedCandidatePairs[0].id,'pair');
  assert.equal(result.pcStats[0].selectedCandidatePairs[0].localCandidateType,'relay');
  assert.equal(result.pcStats[0].selectedCandidatePairs[0].currentRoundTripTime, null);
});

test('remote viewer keeps unavailable timings unknown and uses the transport-selected path', async () => {
  const stats = new Map([
    ['transport', { id: 'transport', type: 'transport', selectedCandidatePairId: 'active' }],
    ['active', { id: 'active', type: 'candidate-pair', state: 'succeeded' }],
    ['older', { id: 'older', type: 'candidate-pair', state: 'succeeded', nominated: true }],
    ['video', { id: 'video', type: 'inbound-rtp', kind: 'video', framesDropped: 0 }],
  ]);
  const snapshot = await collectSnapshot({ evaluate: fn => vm.runInNewContext(`(${fn.toString()})()`, {
    URL, location: { href: 'http://localhost/' }, document: { querySelectorAll: () => [] },
    navigator: { userAgent: 'test' }, window: { __obsPluginPeerConnections: [{ getStats: async () => stats }] },
  }) });
  const [peer] = snapshot.peers;
  assert.equal(peer.selectedCandidatePair.id, 'active');
  assert.equal(peer.selectedCandidatePair.currentRoundTripTime, null);
  assert.equal(peer.inbound[0].jitterBufferDelay, null);
  assert.equal(peer.inbound[0].framesDropped, 0);
});
test('failed pair cannot establish relay coverage even when referenced by transport', async () => {
  const result = await snapshot({ state:'failed', nominated:true });
  assert.equal(result.pcStats[0].selectedCandidatePairs.length,0);
});

test('retains per-track timing counters and an explicit zero receiver target', async () => {
  const result = await snapshot({nominated:true});
  assert.equal(result.pcStats[0].inboundRtp[0].totalDecodeTime,0.1);
  assert.equal(result.pcStats[0].inboundRtp[0].jitterBufferEmittedCount,30);
  assert.equal(result.pcStats[0].receiverBufferTargets[0].jitterBufferTarget,0);
  assert.equal(result.pcStats[0].receiverBufferTargets[0].playoutDelayHint,null);
  assert.equal(result.audioCompensation[0].addedDelayMs,25);
});

test('explicit zero buffering is sent to the viewer, while an unset option preserves defaults', () => {
  assert.equal(viewerParametersFromEnvironment({}).has('buffer'),false);
  assert.equal(viewerParametersFromEnvironment({VDONINJA_VIEW_BUFFER_MS:'0'}).get('buffer'),'0');
});

test('reproduces reported viewer parameters and allows a deliberate buffer override', () => {
  const env={VDONINJA_VIEW_PARAMS:'proaudio=1&noaudioprocessing&buffer=100&audiobuffer=0'};
  assert.equal(viewerParametersFromEnvironment(env).get('buffer'),'100');
  const params=viewerParametersFromEnvironment({...env,VDONINJA_VIEW_BUFFER_MS:'0'});
  assert.equal(params.get('buffer'),'0');
  assert.equal(params.get('audiobuffer'),'0');
  assert.equal(params.has('noaudioprocessing'),true);
});

test('invalid buffer values cannot silently measure the browser default', () => {
  for (const value of ['NaN','Infinity','-1','']) {
    assert.throws(() => viewerParametersFromEnvironment({VDONINJA_VIEW_BUFFER_MS:value}));
  }
});

test('fixed timing probes use the effective URL buffer, including a zero override', () => {
  const env = { VDONINJA_FIXED_VIEW_BUFFER: '1', VDONINJA_VIEW_PARAMS: 'buffer=300' };
  assert.equal(fixedViewerBufferMs(viewerParametersFromEnvironment(env), env), 300);
  env.VDONINJA_VIEW_BUFFER_MS = '0';
  assert.equal(fixedViewerBufferMs(viewerParametersFromEnvironment(env), env), 0);
  const symbolic = new URLSearchParams('buffer=auto');
  assert.equal(fixedViewerBufferMs(symbolic, {}), null);
  assert.throws(() => fixedViewerBufferMs(symbolic, env), /nonnegative number/);
});

test('the remote viewer records whether attached audio can play through the video element', async () => {
  const track = { enabled: true, muted: false, readyState: 'live' };
  const video = {
    muted: false, volume: 1, srcObject: { getAudioTracks: () => [track] },
    getBoundingClientRect: () => ({width: 640, height: 360}),
  };
  const page = { evaluate: fn => vm.runInNewContext(`(${fn.toString()})()`, {
    URL, location: { href: 'http://localhost/' }, document: { querySelectorAll: () => [video] },
    navigator: { userAgent: 'test' }, window: {},
  }) };
  assert.equal((await collectSnapshot(page)).videos[0].playableAudio, true);
  for (const [object, key, value] of [
    [video, 'muted', true], [video, 'volume', 0], [track, 'enabled', false],
    [track, 'muted', true], [track, 'readyState', 'ended'],
  ]) {
    const previous = object[key];
    object[key] = value;
    assert.equal((await collectSnapshot(page)).videos[0].playableAudio, false, key);
    object[key] = previous;
  }
});
