const test = require('node:test');
const assert = require('node:assert/strict');
const { analyzeReceiverLatency, meanDeltaMs, hasNonSilentReceivedAudio } = require('./tools/receiver-latency-analysis.cjs');
const { parsePhases, audioPlaybackMatches } = require('../scripts/browserstack-vdoninja-viewer-check.cjs');

test('audio comparisons reject failed toggles, missing playback and mid-phase restoration', () => {
  const snapshot = audioTracks => ({videos:[{videoTracks:1,videoWidth:1920,audioTracks,playableAudio:audioTracks > 0,paused:false}]});
  assert.equal(audioPlaybackMatches([snapshot(1), snapshot(1)], true), true);
  assert.equal(audioPlaybackMatches([snapshot(0), snapshot(0)], false), true);
  assert.equal(audioPlaybackMatches([snapshot(0), snapshot(1)], false), false);
  assert.equal(audioPlaybackMatches([snapshot(0)], true), false);
  assert.equal(audioPlaybackMatches([], false), false);
  assert.equal(audioPlaybackMatches([{videos:[]}], false), false);
  const muted = snapshot(1); muted.videos[0].playableAudio = false;
  assert.equal(audioPlaybackMatches([muted], true), false);
  assert.equal(audioPlaybackMatches([muted], false), false);
  const paused = snapshot(0); paused.videos[0].paused = true;
  assert.equal(audioPlaybackMatches([paused], false), false);
  assert.equal(audioPlaybackMatches([], undefined), true);
});

test('audio comparison phases preserve explicit false and leave ordinary runs unchanged', () => {
  const phases = parsePhases(JSON.stringify([true, false, true, undefined].map(playAudio => ({
    networkProfile: 'none', durationMs: 120000, playAudio,
  }))));
  assert.deepEqual(phases.map(phase => phase.playAudio), [true, false, true, undefined]);
  assert.equal(Object.hasOwn(phases[3], 'playAudio'), false);
  assert.throws(() => parsePhases('[{"networkProfile":"none","playAudio":"false"}]'), /must be a boolean/);
});

function sample(timestamp, count, delay, extra = {}) {
  return { timestamp, pcStats: [{ inboundRtp: [{ id:'video', kind:'video',
    jitterBufferEmittedCount:count, jitterBufferDelay:delay, ...extra }] }] };
}

test('reports interval delay rather than the misleading lifetime average', () => {
  const result = analyzeReceiverLatency([sample(0, 1000, 100), sample(1000, 1010, 100.1)]);
  assert.ok(Math.abs(result.intervals[0].jitterBufferMs - 10) < 1e-8);
});

test('missing stats, stalled playback and counter resets are unknown, not zero latency', () => {
  assert.equal(meanDeltaMs({}, {}, 'delay', 'count'), null);
  assert.equal(meanDeltaMs({delay:1,count:2}, {delay:2,count:2}, 'delay','count'), null);
  assert.equal(meanDeltaMs({delay:10,count:20}, {delay:1,count:1}, 'delay','count'), null);
  assert.equal(meanDeltaMs({delay:null,count:0}, {delay:1,count:1}, 'delay','count'), null);
});

test('audio samples and video frames stay separate', () => {
  const a = sample(0, 0, 0), b = sample(1000, 30, 0.9);
  a.pcStats[0].inboundRtp.push({id:'audio',kind:'audio',jitterBufferEmittedCount:0,jitterBufferDelay:0});
  b.pcStats[0].inboundRtp.push({id:'audio',kind:'audio',jitterBufferEmittedCount:48000,jitterBufferDelay:2400});
  const result = analyzeReceiverLatency([a,b]);
  assert.equal(result.summary.video.jitterBufferMs.median,30);
  assert.equal(result.summary.audio.jitterBufferMs.median,50);
});

test('new inbound stream establishes a new baseline', () => {
  const result = analyzeReceiverLatency([sample(0, 10, 1), sample(1000, 20, 4,{id:'replacement'})]);
  assert.equal(result.intervals.length,0);
  const changedSsrc=analyzeReceiverLatency([sample(0,10,1,{ssrc:1}),sample(1000,20,4,{ssrc:2})]);
  assert.equal(changedSsrc.intervals.length,0);
});

test('first and last minute reveal buffer growth', () => {
  const result = analyzeReceiverLatency([sample(0,0,0),sample(60000,60,0.6),
    sample(120000,120,6.6), sample(180000,180,13.8)]);
  assert.ok(Math.abs(result.summary.video.bufferGrowthMs - 110) < 1e-8);
});

test('even interval counts use the midpoint of both central delays', () => {
  const result = analyzeReceiverLatency([sample(0, 0, 0), sample(1000, 1, 0.01), sample(2000, 2, 0.04)]);
  assert.equal(result.summary.video.jitterBufferMs.median, 20);
});

test('a partial second minute cannot establish final-minute growth', () => {
  const result = analyzeReceiverLatency([sample(0, 0, 0), sample(60000, 60, 6), sample(61000, 61, 7)]);
  assert.equal(result.summary.video.lastMinuteBufferMs, null);
  assert.equal(result.summary.video.bufferGrowthMs, null);
});

test('short runs cannot claim a distinct final minute comparison', () => {
  const result = analyzeReceiverLatency([sample(0,0,0),sample(1000,1,0.1)]);
  assert.equal(result.summary.video.lastMinuteBufferMs,null);
  assert.equal(result.summary.video.bufferGrowthMs,null);
});

test('accepts BrowserStack reports without substituting zeros for absent decode stats', () => {
  const snapshots = [0,1].map(i => ({timestamp:i*1000,peers:[{inbound:[{kind:'audio',
    jitterBufferDelay:i*2,jitterBufferEmittedCount:i*100}],selectedCandidatePair:{currentRoundTripTime:0.04}}]}));
  const result=analyzeReceiverLatency(snapshots);
  assert.equal(result.summary.audio.jitterBufferMs.median,20);
  assert.equal(result.summary.audio.rttMs.median,40);
  assert.equal(result.summary.audio.decodeMs,null);
});

test('rejects duplicate and backward sample times', () => {
  const result = analyzeReceiverLatency([sample(1000,0,0),sample(1000,1,1),sample(0,2,2)]);
  assert.equal(result.intervals.length,0);
});

test('audio energy distinguishes a silent fixture from decoded sound', () => {
  const samples=[0,1].map(i => ({timestamp:i*1000, peers:[{inbound:[{
    kind:'audio',totalAudioEnergy:i*0.1,jitterBufferEmittedCount:i*100,jitterBufferDelay:i,
  }]}]}));
  assert.equal(analyzeReceiverLatency(samples).summary.audio.audioEnergy,0.1);
  samples[1].peers[0].inbound[0].totalAudioEnergy=0;
  assert.equal(analyzeReceiverLatency(samples).summary.audio.audioEnergy,0);
  delete samples[1].peers[0].inbound[0].totalAudioEnergy;
  assert.equal(analyzeReceiverLatency(samples).summary.audio.audioEnergy,null);
});

test('direct playback requires positive audio energy when PCM was not captured', () => {
  assert.equal(hasNonSilentReceivedAudio({summary:{audio:{audioEnergy:1}}}),true);
  for (const audioEnergy of [0,null,undefined,NaN]) {
    assert.equal(hasNonSilentReceivedAudio({summary:{audio:{audioEnergy}}}),false);
  }
});

test('verified Web Audio PCM can establish signal presence despite a zero WebRTC counter', () => {
  const capture={contextState:'running',webAudioPlayoutAnalysis:{
    analyzedDurationSeconds:10,medianRms:0.02,minimumToneRms:0.01,ok:false,
  }};
  // Continuity is a separate gate; a sawtooth fixture is not a clean sine wave.
  assert.equal(hasNonSilentReceivedAudio({summary:{audio:{audioEnergy:0}}},capture),true);
  capture.webAudioPlayoutAnalysis.medianRms=0;
  assert.equal(hasNonSilentReceivedAudio({summary:{audio:{audioEnergy:1}}},capture),false);
});

test('empty, suspended or failed PCM capture cannot establish signal presence', () => {
  const analysis={analyzedDurationSeconds:1,medianRms:0.02,minimumToneRms:0.01};
  const capture={contextState:'running',rawTrack:{analysis}};
  assert.equal(hasNonSilentReceivedAudio(null,capture),true);
  assert.equal(hasNonSilentReceivedAudio(null,{...capture,contextState:'suspended'}),false);
  assert.equal(hasNonSilentReceivedAudio(null,{...capture,error:'capture failed'}),false);
  assert.equal(hasNonSilentReceivedAudio(null,{...capture,rawTrack:{analysis,error:'worker failed'}}),false);
  assert.equal(hasNonSilentReceivedAudio(null,{contextState:'running'}),false);
  analysis.analyzedDurationSeconds=0;
  assert.equal(hasNonSilentReceivedAudio(null,capture),false);
});
