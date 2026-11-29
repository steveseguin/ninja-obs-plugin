// Receiver counters are cumulative. Subtract adjacent samples before computing
// delay; a lifetime average conceals both buffer growth and subsequent recovery.
// These measurements do not include capture, encoding, or physical display delay.
function delta(before, after, key) {
  if (!Number.isFinite(before[key]) || !Number.isFinite(after[key])) return null;
  const value = after[key] - before[key];
  return value >= 0 ? value : null;
}

function meanDeltaMs(before, after, numerator, denominator) {
  const elapsed = delta(before, after, numerator);
  const count = delta(before, after, denominator);
  return elapsed !== null && count > 0 ? (elapsed * 1000) / count : null;
}

function tracks(snapshot) {
  const result = new Map();
  for (const [peerIndex, peer] of (snapshot.pcStats || snapshot.peers || []).entries()) {
    for (const [trackIndex, track] of (peer.inboundRtp || peer.inbound || []).entries()) {
      const kind = track.kind || track.mediaType;
      if (kind !== 'video' && kind !== 'audio') continue;
      const key = `${peerIndex}:${kind}:${track.id ?? trackIndex}:${track.ssrc ?? ''}`;
      result.set(key, { track, peer, kind });
    }
  }
  return result;
}

function describe(values) {
  const sorted = values.filter(Number.isFinite).sort((a, b) => a - b);
  if (!sorted.length) return null;
  const middle = Math.floor(sorted.length / 2);
  return {
    count: sorted.length,
    median: sorted.length % 2 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2,
    p95: sorted[Math.ceil(sorted.length * 0.95) - 1],
    max: sorted[sorted.length - 1],
  };
}

function analyzeReceiverLatency(samples) {
  const intervals = [];
  const origin = samples[0]?.timestamp;
  for (let index = 1; index < samples.length; index++) {
    const first = samples[index - 1];
    const last = samples[index];
    const seconds = (last.timestamp - first.timestamp) / 1000;
    if (!Number.isFinite(seconds) || seconds <= 0) continue;
    const previous = tracks(first);
    for (const [key, { track, peer, kind }] of tracks(last)) {
      const before = previous.get(key)?.track;
      if (!before) continue;
      const pair = peer.selectedCandidatePair || peer.selectedCandidatePairs?.[0];
      const bytes = delta(before, track, 'bytesReceived');
      intervals.push({
        key, kind, fromSeconds: (first.timestamp - origin) / 1000,
        toSeconds: (last.timestamp - origin) / 1000,
        jitterBufferMs: meanDeltaMs(before, track, 'jitterBufferDelay', 'jitterBufferEmittedCount'),
        targetBufferMs: meanDeltaMs(before, track, 'jitterBufferTargetDelay', 'jitterBufferEmittedCount'),
        minimumBufferMs: meanDeltaMs(before, track, 'jitterBufferMinimumDelay', 'jitterBufferEmittedCount'),
        decodeMs: meanDeltaMs(before, track, 'totalDecodeTime', 'framesDecoded'),
        processingMs: meanDeltaMs(before, track, 'totalProcessingDelay', 'framesDecoded'),
        rttMs: Number.isFinite(pair?.currentRoundTripTime) ? pair.currentRoundTripTime * 1000 : null,
        receivedKbps: bytes === null ? null : bytes * 8 / seconds / 1000,
        framesDecoded: delta(before, track, 'framesDecoded'),
        framesDropped: delta(before, track, 'framesDropped'),
        freezes: delta(before, track, 'freezeCount'),
        concealedSamples: delta(before, track, 'concealedSamples'),
        audioEnergy: delta(before, track, 'totalAudioEnergy'),
      });
    }
  }
  const durationSeconds = samples.length > 1 ? (samples.at(-1).timestamp - origin) / 1000 : 0;
  const summary = {};
  for (const kind of ['video', 'audio']) {
    const selected = intervals.filter((interval) => interval.kind === kind);
    const firstMinute = selected.filter((interval) => interval.toSeconds <= 60);
    const lastMinute = selected.filter((interval) => durationSeconds >= 120 && interval.fromSeconds >= durationSeconds - 60);
    const firstBuffer = describe(firstMinute.map((interval) => interval.jitterBufferMs));
    const lastBuffer = describe(lastMinute.map((interval) => interval.jitterBufferMs));
    summary[kind] = {
      intervals: selected.length,
      jitterBufferMs: describe(selected.map((interval) => interval.jitterBufferMs)),
      firstMinuteBufferMs: firstBuffer,
      lastMinuteBufferMs: lastBuffer,
      bufferGrowthMs: firstBuffer && lastBuffer ? lastBuffer.median - firstBuffer.median : null,
      decodeMs: describe(selected.map((interval) => interval.decodeMs)),
      rttMs: describe(selected.map((interval) => interval.rttMs)),
      receivedKbps: describe(selected.map((interval) => interval.receivedKbps)),
      audioEnergy: selected.some((interval) => interval.audioEnergy !== null)
        ? selected.reduce((sum, interval) => sum + (interval.audioEnergy ?? 0), 0) : null,
    };
  }
  return { durationSeconds, summary, intervals };
}

function hasNonSilentReceivedAudio(latency, capture) {
  // Chromium can report zero totalAudioEnergy when Web Audio consumes the
  // receiver. Prefer an explicitly captured PCM track when one is available.
  // This checks signal presence, not continuity, A/V sync, or physical speakers.
  if (capture) {
    const analysis = capture.rawTrack?.analysis || capture.webAudioPlayoutAnalysis;
    return capture.contextState === 'running' && !capture.error && !capture.rawTrack?.error &&
      Number.isFinite(analysis?.analyzedDurationSeconds) && analysis.analyzedDurationSeconds > 0 &&
      Number.isFinite(analysis?.medianRms) && Number.isFinite(analysis?.minimumToneRms) &&
      analysis.minimumToneRms > 0 && analysis.medianRms >= analysis.minimumToneRms;
  }
  return Number.isFinite(latency?.summary?.audio?.audioEnergy) && latency.summary.audio.audioEnergy > 0;
}

module.exports = { analyzeReceiverLatency, meanDeltaMs, hasNonSilentReceivedAudio };
