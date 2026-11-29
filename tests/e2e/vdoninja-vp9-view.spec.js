// Exercise VP9 publishing and decoding with separate browser contexts.
const { test, expect } = require("@playwright/test");
const { buildScenarioUrls } = require("./vdo-config");

test.use({
  launchOptions: {
    args: [
      "--autoplay-policy=no-user-gesture-required",
      "--use-fake-ui-for-media-stream",
      "--use-fake-device-for-media-stream",
      "--allow-http-screen-capture",
    ],
  },
});

function installPeerCollectorScript() {
  return () => {
    window.__pcList = [];
    const NativePC = window.RTCPeerConnection;
    if (!NativePC) return;
    window.RTCPeerConnection = function (...args) {
      const pc = new NativePC(...args);
      window.__pcList.push(pc);
      return pc;
    };
    window.RTCPeerConnection.prototype = NativePC.prototype;
  };
}

async function decodedVp9Frames(page) {
  return page.evaluate(async () => {
    let frames = 0;
    for (const pc of window.__pcList) {
      if (pc.connectionState !== "connected") continue;
      const reports = await pc.getStats();
      for (const stat of reports.values()) {
        if (stat.type === "inbound-rtp" && stat.kind === "video" &&
            reports.get(stat.codecId)?.mimeType.toLowerCase() === "video/vp9") {
          frames += stat.framesDecoded || 0;
        }
      }
    }
    return frames;
  });
}

async function nudgePage(page) {
  const viewport = page.viewportSize() || { width: 1280, height: 720 };
  await page.mouse.click(Math.floor(viewport.width / 2), Math.floor(viewport.height / 2));
}

test("vdo.ninja browser viewer decodes live VP9 video", async ({ browser }) => {
  test.setTimeout(180000);

  const { pushUrl, viewUrl } = buildScenarioUrls();
  const publisherUrl = new URL(pushUrl);
  const viewerUrl = new URL(viewUrl);
  publisherUrl.searchParams.set("codec", "vp9");
  viewerUrl.searchParams.set("codec", "vp9");

  const publisherContext = await browser.newContext({ permissions: ["camera", "microphone"] });
  const viewerContext = await browser.newContext();

  const publisher = await publisherContext.newPage();
  const viewer = await viewerContext.newPage();

  await viewer.addInitScript(installPeerCollectorScript());

  await publisher.goto(publisherUrl.href, { waitUntil: "domcontentloaded", timeout: 60000 });
  await publisher.waitForTimeout(12000);

  // Dismiss camera-share prompt if shown
  const cameraButton = publisher.getByRole("button", { name: /share your camera/i });
  if (await cameraButton.isVisible().catch(() => false)) {
    await cameraButton.click({ timeout: 3000 }).catch(() => {});
  }
  await nudgePage(publisher);
  await publisher.waitForTimeout(7000);

  await viewer.goto(viewerUrl.href, { waitUntil: "domcontentloaded", timeout: 60000 });
  await nudgePage(viewer);
  await expect.poll(() => decodedVp9Frames(viewer), { timeout: 60000 }).toBeGreaterThan(0);
  const initialFrames = await decodedVp9Frames(viewer);
  await expect.poll(() => decodedVp9Frames(viewer), { timeout: 15000 }).toBeGreaterThan(initialFrames + 10);

  await viewerContext.close();
  await publisherContext.close();
});
