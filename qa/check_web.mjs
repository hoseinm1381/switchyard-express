import assert from "node:assert/strict";
import { spawn, execFileSync } from "node:child_process";
import { createServer } from "node:http";
import { mkdir, mkdtemp, readFile, readdir, rename, rm, writeFile } from "node:fs/promises";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { setTimeout as delay } from "node:timers/promises";
import { gzipSync } from "node:zlib";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const legacyWebsite = process.env.SWITCHYARD_LEGACY_WEB_DIR ? resolve(process.env.SWITCHYARD_LEGACY_WEB_DIR) : null;
const evidence = resolve(process.env.SWITCHYARD_WEB_EVIDENCE || join(root, "release", "media"));
const scratchRoot = join(root, ".scratch");
const scratchPrefix = join(scratchRoot, "chrome-switchyard-");
const chrome = process.env.SWITCHYARD_CHROME || "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe";
const types = { html: "text/html", wasm: "application/wasm", js: "text/javascript", png: "image/png", pck: "application/octet-stream" };
const smokeOnly = process.argv.includes("--capture");
const portalPreview = process.argv.includes("--portal-preview");
const localePreview = process.argv.includes("--locale-preview");
const keyboardPreview = process.argv.includes("--keyboard-preview");
const persianCampaign = localePreview && process.argv.includes("--persian-campaign");
const finalePreview = process.argv.includes("--finale-preview");
const brassbellPreview = process.argv.includes("--brassbell-preview");
const fogbrookPreview = process.argv.includes("--fogbrook-preview");
const frostpeakPreview = process.argv.includes("--frostpeak-preview");
const stormwatchPreview = process.argv.includes("--stormwatch-preview");
const heartlinePreview = process.argv.includes("--heartline-preview");
const gpu = process.argv.includes("--gpu");
const desktopWindow = process.argv.includes("--desktop-window");
const diorama = process.argv.includes("--diorama");
const lifecycleOnly = process.argv.includes("--lifecycle-only");
const workshopOnly = process.argv.includes("--workshop");
const upgrade = process.argv.includes("--upgrade");
const nested = process.argv.includes("--nested");
const useCompression = process.argv.includes("--gzip");
const prefix = nested ? "/preview/switchyard/" : "/";
const transferPayloads = new Map();
let servingLegacy = upgrade && Boolean(legacyWebsite);
const record = process.argv.includes("--record") && !smokeOnly && !portalPreview && !localePreview && !keyboardPreview && !finalePreview
    && !brassbellPreview && !fogbrookPreview && !frostpeakPreview && !stormwatchPreview && !heartlinePreview;
const retainMedia = !portalPreview && !process.argv.includes("--check-only");

await mkdir(scratchRoot, { recursive: true });
const scratch = await mkdtemp(scratchPrefix);
const website = process.env.SWITCHYARD_WEB_DIR ? resolve(process.env.SWITCHYARD_WEB_DIR) : join(scratch, "web");
let files;
let legacyFiles;
try {
    if (!process.env.SWITCHYARD_WEB_DIR) {
        const project = await readFile(join(root, "project.godot"), "utf8");
        const version = project.match(/^config\/version="([^"]+)"/m)?.[1];
        assert(version, "Could not read the game version from project.godot.");
        const args = ["-B", "-m", "zipfile", "-e", join(root, "release", `SwitchyardExpress-${version}-web.zip`), website];
        try {
            execFileSync("python", args, { stdio: "inherit" });
        } catch (error) {
            if (error.code !== "ENOENT" || process.platform !== "win32") throw error;
            execFileSync("py", ["-3", ...args], { stdio: "inherit" });
        }
    }
    files = new Set(await readdir(website));
    if (servingLegacy) {
        assert.notEqual(website, legacyWebsite, "Point the legacy and current Web directories to separate exports.");
        legacyFiles = new Set(await readdir(legacyWebsite));
    }
    if (retainMedia) await mkdir(evidence, { recursive: true });
} catch (error) {
    await rm(scratch, { recursive: true, force: true });
    throw error;
}

async function retry(fn, message, deadline = 30000) {
    const start = Date.now();
    do {
        try {
            const result = await fn();
            if (result) return result;
        } catch {
            // The browser and its debugging socket are created asynchronously.
        }
        await delay(250);
    } while (Date.now() - start < deadline);
    throw new Error(message);
}

const server = createServer(async (request, response) => {
    const pathname = new URL(request.url, "http://localhost").pathname;
    if (!pathname.startsWith(prefix)) {
        response.writeHead(404).end();
        return;
    }
    const route = pathname.slice(prefix.length) || "index.html";
    if ((upgrade || finalePreview || brassbellPreview || fogbrookPreview || frostpeakPreview || stormwatchPreview
        || heartlinePreview || persianCampaign) && route === "qa-profile") {
        response.writeHead(200, {"Content-Type": "text/html"}).end("<!doctype html><title>Switchyard QA profile</title>");
        return;
    }
    if (!(servingLegacy ? legacyFiles : files).has(route)) {
        response.writeHead(404).end();
        return;
    }
    const extension = route.split(".").at(-1);
    const filename = join(servingLegacy ? legacyWebsite : website, route);
    const headers = {"Content-Type": types[extension] || "application/octet-stream", "Cache-Control": "no-store"};
    let content;
    if (useCompression && ["pck", "wasm", "js"].includes(extension) && request.headers["accept-encoding"]?.includes("gzip")) {
        if (!transferPayloads.has(filename)) transferPayloads.set(filename, gzipSync(await readFile(filename)));
        content = transferPayloads.get(filename);
        headers["Content-Encoding"] = "gzip";
    } else {
        content = await readFile(filename);
    }
    headers["Content-Length"] = content.length;
    response.writeHead(200, headers);
    response.end(content);
});
await new Promise((ready) => server.listen(0, "127.0.0.1", ready));
const game = "http://127.0.0.1:" + server.address().port + prefix;
const browser = spawn(chrome, [
    ...(desktopWindow ? ["--window-position=-2400,0", "--disable-features=CalculateNativeWinOcclusion",
        "--disable-backgrounding-occluded-windows", "--disable-renderer-backgrounding"] : ["--headless=new"]),
    "--no-first-run", "--no-default-browser-check", "--no-proxy-server",
    "--disable-background-networking", "--disable-default-apps", "--disable-extensions",
    "--remote-debugging-port=0",
    ...(process.argv.includes("--muted") ? ["--mute-audio"] : []),
    ...(!gpu && !desktopWindow ? ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"] : []),
    "--user-data-dir=" + scratch, "about:blank",
], { windowsHide: true, stdio: "ignore" });
browser.on("error", (error) => console.error(error.message));

let socket;
const outstanding = new Map();
const gameErrors = [];
const captured = [];
let serial = 0;
const browserExited = new Promise((done) => {
    browser.once("exit", done);
    browser.once("error", done);
});

function command(method, params = {}) {
    return new Promise((resolve, reject) => {
        const id = ++serial;
        const timeout = setTimeout(() => {
            outstanding.delete(id);
            reject(new Error("Chrome did not respond to " + method + "."));
        }, method === "Page.captureScreenshot" || method === "Page.navigate" ? 45000 : 20000);
        const settle = (callback) => (value) => {
            clearTimeout(timeout);
            callback(value);
        };
        outstanding.set(id, { resolve: settle(resolve), reject: settle(reject) });
        try {
            socket.send(JSON.stringify({ id, method, params }));
        } catch (error) {
            outstanding.delete(id);
            settle(reject)(error);
        }
    });
}

async function evaluate(expression) {
    const result = await command("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
    if (result.exceptionDetails) throw new Error(result.exceptionDetails.text);
    return result.result.value;
}

async function capture(name) {
    const result = await command("Page.captureScreenshot", { format: "webp", quality: 88 });
    if (retainMedia) {
        await writeFile(join(evidence, name + ".webp"), Buffer.from(result.data, "base64"));
    }
    return result.data;
}

async function key(key, code, virtualCode) {
    const args = { key, code, windowsVirtualKeyCode: virtualCode, nativeVirtualKeyCode: virtualCode };
    await command("Input.dispatchKeyEvent", { type: "rawKeyDown", ...args });
    await command("Input.dispatchKeyEvent", { type: "keyUp", ...args });
}

async function click(x, y) {
    await command("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 });
    await command("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 });
}

async function touch(x, y) {
    await command("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x, y }] });
    await command("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
}

async function writePreview() {
    if (captured.length < 15) throw new Error("Too few gameplay frames for the preview.");
    const framesPerSecond = 20;
    const first = captured[0].at;
    const last = captured.at(-1).at;
    const ffmpeg = process.env.SWITCHYARD_FFMPEG || "ffmpeg";
    const staged = join(scratch, "first-dispatch.pending.mp4");
    const encoder = spawn(ffmpeg, [
        "-nostdin", "-v", "error", "-y", "-f", "image2pipe", "-framerate", String(framesPerSecond),
        "-c:v", "mjpeg", "-i", "-", "-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2", "-an",
        "-c:v", "libx264", "-crf", "22", "-pix_fmt", "yuv420p", "-movflags", "+faststart", staged,
    ], { windowsHide: true, stdio: ["pipe", "ignore", "inherit"] });
    const complete = new Promise((resolve, reject) => {
        encoder.once("error", reject);
        encoder.once("exit", (code) => code === 0 ? resolve() : reject(new Error("Preview encoder exited " + code)));
        encoder.stdin.once("error", reject);
    });
    let index = 0;
    for (let at = first; at <= last; at += 1 / framesPerSecond) {
        while (index + 1 < captured.length && captured[index + 1].at <= at) index++;
        const frame = Buffer.from(captured[index].jpeg, "base64");
        if (!encoder.stdin.write(frame)) {
            const drain = new Promise((ready) => encoder.stdin.once("drain", ready));
            await Promise.race([drain, complete]);
        }
    }
    encoder.stdin.end();
    await complete;
    await rename(staged, join(evidence, "first-dispatch.mp4"));
    console.log("PREVIEW " + (last - first).toFixed(1) + "s captured from play in the Web build.");
}

async function viewport(width, height, mobile, deviceScaleFactor = 1) {
    await command("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor, mobile,
        screenWidth: width, screenHeight: height, screenOrientation: { type: width > height ? "landscapePrimary" : "portraitPrimary", angle: 0 } });
    await command("Emulation.setTouchEmulationEnabled", { enabled: mobile });
    await delay(500);
}

async function navigate(url) {
    let navigation = await command("Page.navigate", { url });
    for (let attempt = 0; navigation.errorText === "net::ERR_ABORTED" && attempt < 3; attempt++) {
        await delay(500);
        navigation = await command("Page.navigate", { url });
    }
    if (navigation.errorText) throw new Error(navigation.errorText);
}

async function load() {
    await navigate(portalPreview ? game + "?crazygames_preview=1" : game);
    await retry(async () => evaluate("document.querySelector('canvas')?.width > 0 && !document.querySelector('#status')"),
        "The Godot export did not finish loading.", 60000);
    await delay(800);
}

async function saved() {
    return evaluate("(async () => { const dbs = await indexedDB.databases(); for (const info of dbs) { const keys = await new Promise((ok) => { const request = indexedDB.open(info.name); request.onerror = () => ok([]); request.onsuccess = () => { const db = request.result; if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); ok([]); return; } const rows = db.transaction('FILE_DATA').objectStore('FILE_DATA').getAllKeys(); rows.onsuccess = () => { db.close(); ok(rows.result); }; rows.onerror = () => { db.close(); ok([]); }; }; }); if (keys.some((key) => String(key).endsWith('/dispatch.save'))) return true; } return false; })()");
}

async function storedProfile() {
    return evaluate(`(async () => {
        const request = (operation) => new Promise((ok, fail) => {
            operation.onsuccess = () => ok(operation.result);
            operation.onerror = () => fail(operation.error);
        });
        for (const info of await indexedDB.databases()) {
            const db = await request(indexedDB.open(info.name));
            try {
                if (!db.objectStoreNames.contains('FILE_DATA')) continue;
                const store = db.transaction('FILE_DATA').objectStore('FILE_DATA');
                const key = (await request(store.getAllKeys())).find(key => String(key).endsWith('/dispatch.save'));
                if (!key) continue;
                const { contents } = await request(store.get(key));
                return btoa(Array.from(contents, byte => String.fromCharCode(byte)).join(''));
            } finally {
                db.close();
            }
        }
        return null;
    })()`);
}

async function mailIsPastTheTurnout() {
    const sample = await command("Page.captureScreenshot", {
        format: "png", captureBeyondViewport: false, clip: {x: 520, y: 153, width: 160, height: 62, scale: 1},
    });
    const url = JSON.stringify("data:image/png;base64," + sample.data);
    return evaluate(`(async () => {
        const image = new Image();
        image.src = ${url};
        await image.decode();
        const surface = new OffscreenCanvas(image.width, image.height);
        const context = surface.getContext('2d');
        context.drawImage(image, 0, 0);
        const pixels = context.getImageData(0, 0, image.width, image.height).data;
        let mailPixels = 0;
        for (let offset = 0; offset < pixels.length; offset += 4) {
            if (Math.abs(pixels[offset] - 183) <= 18 && Math.abs(pixels[offset+1] - 94) <= 17
                && Math.abs(pixels[offset+2] - 103) <= 17) mailPixels++;
        }
        return mailPixels >= 18;
    })()`);
}

async function dispatchTutorial() {
    const clock = async () => (await command("Page.captureScreenshot", {
        format: "png", captureBeyondViewport: false, clip: { x: 1018, y: 27, width: 82, height: 34, scale: 1 },
    })).data;
    let previous = await clock();
    let secondsSeen = 0;
    // Wait on the game's clock so a slow software render cannot advance the switch too early.
    await key("1", "Digit1", 49);
    await key("Escape", "Escape", 27);
    await click(106, 725);
    await retry(async () => {
        const current = await clock();
        if (current !== previous) {
            previous = current;
            secondsSeen++;
        }
        return secondsSeen >= 9;
    }, "The dispatch clock did not advance through the mail train's turnout.", 75000);
    await key("d", "KeyD", 68);
    await key("3", "Digit3", 51);
    await retry(saved, "The completed tutorial did not persist to IndexedDB.", 50000);
}

async function checkDiorama(gameTarget) {
    await key("Enter", "Enter", 13);
    await delay(950);
    const introduction = await capture("diorama-web-planning");
    await key("Enter", "Enter", 13);
    await delay(240);
    const nextSpeaker = await capture("diorama-web-conversation-next");
    assert.notEqual(nextSpeaker, introduction, "Advancing the centered conversation did not change the rendered dialogue.");
    await key("Escape", "Escape", 27);
    await delay(200);
    const point = async () => (await command("Page.captureScreenshot", {
        format: "png", captureBeyondViewport: false, clip: { x: 379, y: 266, width: 46, height: 46, scale: 1 },
    })).data;
    const initial = await point();
    await key("d", "KeyD", 68);
    await retry(async () => await point() !== initial, "Keyboard did not change the projected point.", 6000);
    await key("d", "KeyD", 68);
    await retry(async () => await point() === initial, "Keyboard did not restore the projected point.", 6000);
    await retry(() => evaluate("window.switchyardAudioContexts.some(context => context.state === 'running')"),
        "Web audio did not activate after a user gesture.", 6000);
    console.log("WEB audio activated after input; first playable shift data: " + JSON.stringify(await evaluate(`(() => {
        const navigation = performance.getEntriesByType('navigation')[0];
        const resources = performance.getEntriesByType('resource').filter(entry => entry.name.startsWith(location.origin));
        return {path: location.pathname, wall_ms: Math.round(performance.now()),
            received_bytes: (navigation?.transferSize || 0) + resources.reduce((sum, entry) => sum + entry.transferSize, 0),
            packages: resources.filter(entry => entry.name.endsWith('.pck') || entry.name.endsWith('.wasm'))
                .map(entry => ({name: entry.name.split('/').at(-1), wire: entry.encodedBodySize, raw: entry.decodedBodySize}))};
    })()`)));
    await dispatchTutorial();
    await delay(4200); // The save settles before the victory cinematic finishes.
    await capture("diorama-web-shift-report");
    await load();
    assert(await saved(), "The version-1 save disappeared after reload.");
    assert.equal(recordedCoins(await storedProfile()), 115, "The tutorial did not restore its three-star reward.");
    console.log("WEB diorama desktop dispatch and same-origin IndexedDB reload passed with 115 Rail Coins.");
    await checkLayoutAndLifecycle(gameTarget);
    assert(await saved(), "The save disappeared after the browser resumed the page.");
}

function recordedCoins(encoded) {
    const bytes = Buffer.from(encoded, "base64");
    const coinKey = Buffer.from([4, 0, 0, 0, 5, 0, 0, 0, 99, 111, 105, 110, 115, 0, 0, 0]);
    const keyOffset = bytes.indexOf(coinKey, 32);
    assert(keyOffset >= 32, "The save dictionary is missing its coin balance.");
    const offset = keyOffset + coinKey.length;
    assert.equal(bytes.readUInt32LE(offset), 2, "Saved coin value is not a Godot 32-bit integer.");
    return bytes.readInt32LE(offset + 4);
}

async function checkWorkshop() {
    await click(126, 592);
    await delay(650);
    await capture("web-garage-fresh");
    const activeModel = () => regionColors([224, 323, 180, 129], [0x5d8840, 0x7cb33e, 0xa4d25e, 0xc0fb7c], 27);
    const paintBefore = (await activeModel()).reduce((a, b) => a + b);
    await click(972, 405);
    await delay(800);
    await capture("web-garage-dragon");
    await retry(async () => (await activeModel()).reduce((a, b) => a + b) > paintBefore + 400,
        "Clicking Little Dragon did not render its green livery in the export.");
    assert(!await saved(), "Trying a catalogue model wrote a fresh profile.");
    await click(52, 41);
    await delay(300);
    await key("Enter", "Enter", 13);
    await delay(1000);
    await dispatchTutorial();
    const beforePurchase = await storedProfile();
    assert(beforePurchase && recordedCoins(beforePurchase) >= 83, "Dispatch did not earn enough for the previewed item.");
    await load();
    await click(359, 591);
    await delay(500);
    await click(972, 405);
    await click(957, 741);
    await delay(350);
    await capture("web-purchase-ticket");
    await key("Escape", "Escape", 27);
    await delay(350);
    assert.equal(await storedProfile(), beforePurchase, "Cancel changed the saved profile.");
    await click(957, 741);
    await delay(400);
    await click(584, 442);
    const bought = await retry(async () => {
        const profile = await storedProfile();
        return profile && recordedCoins(profile) === recordedCoins(beforePurchase) - 83 && profile;
    }, "Confirmed purchase did not debit 83 Rail Coins exactly once.", 30000);
    await capture("web-purchase-complete");
    await click(957, 741);
    const equipped = await retry(async () => {
        const profile = await storedProfile();
        return profile && profile !== bought && recordedCoins(profile) === recordedCoins(bought) && profile;
    }, "Equipping the purchased build did not persist with the same balance.", 30000);
    await viewport(844, 390, true, 2);
    await load();
    assert.equal(await storedProfile(), equipped, "The Web export changed purchased or equipped data after reload.");
    const compactTitle = await command("Page.captureScreenshot", {format: "webp", quality: 88});
    await touch(326, 294);
    await delay(650);
    assert.notEqual(await capture("web-garage-equipped-landscape"), compactTitle.data, "Landscape touch did not open the Garage.");
    console.log("WEB Garage preview, purchase cancel, exact debit, equipment, IndexedDB reload and 844×390 touch passed.");
}

async function checkLayoutAndLifecycle(gameTarget) {
    await viewport(844, 390, true, 2);
    assert.deepEqual(await evaluate("[innerWidth, innerHeight]"), [844, 390]);
    assert.ok(Math.abs(await evaluate("devicePixelRatio") - 2) < 0.001);
    await retry(() => evaluate("document.querySelector('canvas')?.width === 1688 && document.querySelector('canvas')?.height === 780"),
        "The export did not use the full backing resolution at 844 × 390 and DPR 2.", 6000);
    console.log("WEB canvas 1688 × 780 at 844 × 390 CSS and DPR 2.");
    const menu = await capture("diorama-web-landscape");
    await touch(110, 250);
    await delay(800);
    assert.notEqual(await capture("diorama-web-touch"), menu, "Landscape touch did not open a shift.");
    const dispatchClock = async () => (await command("Page.captureScreenshot", {
        format: "png", captureBeyondViewport: false, clip: {x: 726, y: 21, width: 52, height: 19, scale: 1},
    })).data;
    const planningClock = await dispatchClock();
    await touch(78, 328);
    await retry(async () => await dispatchClock() !== planningClock,
        "The landscape Begin Dispatch button did not start the clock.", 10000);
    const {targetId: background} = await command("Target.createTarget", {url: "about:blank"});
    await command("Target.activateTarget", {targetId: background});
    await retry(() => evaluate("document.visibilityState === 'hidden'"), "Game page did not enter the background.", 5000);
    await delay(1000);
    await command("Target.activateTarget", {targetId: gameTarget});
    await command("Page.bringToFront");
    await retry(() => evaluate("document.visibilityState === 'visible'"), "Game page did not return to the foreground.", 5000);
    const resumedClock = await dispatchClock();
    await key("3", "Digit3", 51);
    await retry(async () => await dispatchClock() !== resumedClock,
        "The foreground dispatch clock did not resume.", 10000);
    await command("Target.closeTarget", {targetId: background});
    console.log("WEB active page regained focus and accepted input after real tab backgrounding.");
    await viewport(390, 844, true, 2);
    assert.match(await evaluate("getComputedStyle(document.body,'::after').content"), /Rotate/);
    await viewport(768, 1024, true, 2);
    assert.match(await evaluate("getComputedStyle(document.body,'::after').content"), /Rotate/);
    console.log("WEB landscape touch and both phone and tablet portrait notices passed.");
    await viewport(1920, 1080, false);
    await load();
    assert.deepEqual(await evaluate("[innerWidth, innerHeight]"), [1920, 1080]);
    const wideMenu = await capture("diorama-web-wide-menu");
    await key("Enter", "Enter", 13);
    await delay(850);
    assert.notEqual(await capture("diorama-web-wide-shift"), wideMenu, "The saved campaign did not open at 1920 × 1080.");
    console.log("WEB diorama rendered at 1920 × 1080 and opened the campaign.");
}

async function checkLegacyUpgrade() {
    const profile = await readFile(join(root, "qa", "baseline_2d", "dispatch-v1.save"));
    const isPersian = () => evaluate("document.body.style.getPropertyValue('--switchyard-portrait').includes('قطارها')");
    assert(!await isPersian(), "The game should start with a fresh English profile.");
    await installProfile(profile);
    const switchedBuilds = servingLegacy;
    if (switchedBuilds) {
        await load();
        assert(await isPersian(), "The original build did not restore the profile's Persian setting.");
        assert.equal(await storedProfile(), profile.toString("base64"), "The original game did not retain the v1 fixture bytes.");
        await capture("legacy-fixture-home");
        servingLegacy = false;
    }
    await load();
    assert(await saved(), "The v1 save disappeared after switching builds under the same origin.");
    assert(await isPersian(), "The diorama build did not restore the profile's Persian setting.");
    assert.equal(await storedProfile(), profile.toString("base64"), "The candidate altered the v1 fixture on load.");
    const continued = await capture("diorama-legacy-fixture-home");
    await key("Enter", "Enter", 13);
    await delay(1050);
    assert.notEqual(await capture("diorama-legacy-fixture-continued"), continued, "Continue did not open a restored shift.");
    assert.match(await evaluate("document.querySelector('meta[name=viewport]').content"), /viewport-fit=cover/);
    console.log(switchedBuilds
        ? "WEB 0.1.14 shift progress restored after switching builds under the same origin."
        : "WEB 0.1.14 save fixture restored by the current build under the same origin.");
}

async function checkPersian() {
    await click(1198, 41);
    await delay(450);
    await capture("locale-settings");
    await click(420, 184);
    await delay(300);
    await capture("locale-picker");
    await click(310, 265);
    const savedLanguage = () => evaluate("document.body.style.getPropertyValue('--switchyard-portrait').includes('قطارها')");
    await retry(savedLanguage, "Settings did not apply Persian", 4000);
    await viewport(844, 390, true);
    await load();
    assert(await savedLanguage(), "Persian did not persist after reload.");
    assert.equal(await evaluate("document.documentElement.lang"), "fa");
    await key("Enter", "Enter", 13);
    await delay(800);
    await capture("mobile-persian");
    await touch(293, 294);
    await delay(350);
    await capture("mobile-persian-planning");
    const turnout = () => command("Page.captureScreenshot", {format: "png", captureBeyondViewport: false, clip: {x: 442, y: 127, width: 55, height: 40, scale: 1}});
    const before = await turnout();
    await touch(465, 145);
    await delay(350);
    assert.notEqual((await turnout()).data, before.data, "The Persian landscape turnout did not respond to touch.");
    await viewport(390, 844, true);
    assert.match(await evaluate("getComputedStyle(document.body,'::after').content"), /دستگاه/);
    console.log("WEB Persian persisted after reload, rendered the portrait notice, and accepted landscape turnout touch input.");
    if (persianCampaign) {
        await viewport(844, 390, true);
        await installProfile("persian");
        await load();
        const menu = await command("Page.captureScreenshot", {format: "webp", quality: 88});
        await key("Enter", "Enter", 13);
        await delay(1100);
        assert.notEqual(await capture("mobile-persian-heartline"), menu.data,
            "The restored Persian profile did not open the last campaign shift.");
        assert(await savedLanguage(), "Opening the final shift changed the Persian text setting.");
        console.log("WEB a restored Persian campaign opened the final dispatch with large text in landscape.");
    }
}

async function checkKeyboard() {
    await click(1198, 41);
    await delay(300);
    await click(380, 614);
    await delay(300);
    await capture("keycap-settings");
    await click(380, 626);
    await key("x", "KeyX", 88);
    await retry(saved, "A keyboard binding did not persist to IndexedDB.", 8000);
    await capture("keycap-rebound");

    await load();
    await key("Enter", "Enter", 13);
    await delay(950);
    await key("Escape", "Escape", 27);
    await delay(250);
    await capture("keyboard-dispatch");
    const turnout = async () => (await command("Page.captureScreenshot", {
        format: "png", captureBeyondViewport: false, clip: {x: 373, y: 264, width: 60, height: 50, scale: 1},
    })).data;
    const original = await turnout();
    await key("d", "KeyD", 68);
    await delay(350);
    assert.ok(await turnout() === original, "The original shortcut still changes the point after a rebind.");
    await key("x", "KeyX", 88);
    await delay(350);
    assert.ok(await turnout() !== original, "The new shortcut did not move the point after reloading.");
    console.log("WEB a remapped point key persisted in IndexedDB and operated the correct turnout after reload.");
}

async function installProfile(fixture) {
    const file = Buffer.isBuffer(fixture) ? fixture : await readFile(join(scratchRoot, fixture + "-profile.save"));
    if (!(await saved())) {
        await click(1198, 41);
        await delay(450);
        await click(420, servingLegacy ? 131 : 184);
        await delay(300);
        if (servingLegacy) await click(290, 189);
        else await click(310, 265);
        await retry(saved, "Chrome did not initialize its local save file.", 15000);
    }
    await navigate(game + "qa-profile");
    await retry(() => evaluate("document.title === 'Switchyard QA profile'"), "Could not close the running engine before installing the QA fixture.");
    const serialized = JSON.stringify(file.toString("base64"));
    const applied = await evaluate(`(async () => {
        const bytes = Uint8Array.from(atob(${serialized}), ch => ch.charCodeAt(0));
        const request = (operation) => new Promise((ok, fail) => {
            operation.onsuccess = () => ok(operation.result);
            operation.onerror = () => fail(operation.error);
        });
        for (const entry of await indexedDB.databases()) {
            const db = await request(indexedDB.open(entry.name));
            if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); continue; }
            const tx = db.transaction('FILE_DATA', 'readwrite');
            const store = tx.objectStore('FILE_DATA');
            const key = (await request(store.getAllKeys())).find(key => String(key).endsWith('/dispatch.save'));
            if (!key) { db.close(); continue; }
            const old = await request(store.get(key));
            const committed = new Promise((ok, fail) => {
                tx.oncomplete = () => ok(true);
                tx.onabort = () => fail(tx.error);
            });
            store.put({...old, timestamp: new Date(), contents: bytes}, key);
            await committed;
            db.close();
            return true;
        }
        return false;
    })()`);
    assert(applied, "The test profile contained no persisted save to replace.");
}

async function checkFinale() {
    await installProfile("finale");
    await load();
    await click(240, 528);
    await delay(500);
    await click(1190, 99);
    await delay(1100);
    const moving = await command("Page.captureScreenshot", {format: "webp", quality: 88});
    await delay(4150);
    const arrived = await capture("finale");
    assert.notEqual(arrived, moving.data, "The reunion frame did not change as the train arrived.");
    await key("Escape", "Escape", 27);
    await delay(650);
    const returned = await command("Page.captureScreenshot", {format: "webp", quality: 88});
    assert.notEqual(returned.data, arrived, "Escape did not return from the cinematic.");
    assert(await saved(), "The completed campaign profile disappeared after the cinematic.");
    console.log("WEB finale replay rendered from the restored completion save and returned after Escape.");
    await checkChapterJournal();
    await click(65, 42);
    await delay(350);
    await click(250, 580);
    await delay(450);
    const list = await command("Page.captureScreenshot", {format: "webp", quality: 88});
    await click(1160, 638);
    await delay(650);
    const planning = await command("Page.captureScreenshot", {format: "webp", quality: 88});
    assert.notEqual(planning.data, list.data, "The unlocked festival did not open from the Heartline card.");
    await click(94, 722);
    await key("3", "Digit3", 51);
    await delay(8300);
    const dispatching = await capture("reopening-festival");
    assert.notEqual(dispatching, planning.data, "The festival dispatch controls did not advance the yard.");
    console.log("WEB festival opened through the completed campaign's Endless menu and began dispatch.");
}

async function checkChapterJournal() {
    const snapshot = () => command("Page.captureScreenshot", {format: "webp", quality: 88});
    await click(1076, 98);
    await delay(680);
    let journal = (await snapshot()).data;
    const appearances = new Set();
    for (const center of [158, 350, 510, 695, 884]) {
        await click(center, 139);
        await delay(1750);
        const scene = center === 510 ? await capture("chapter-frostpeak") : (await snapshot()).data;
        assert.notEqual(scene, journal, "A completed chapter scene did not open from the journal.");
        assert(!appearances.has(scene), "Two journal links presented the same chapter scene.");
        appearances.add(scene);
        await key("Escape", "Escape", 27);
        await delay(450);
        journal = (await snapshot()).data;
        assert.notEqual(journal, scene, "Escape did not return to the journal.");
    }
    assert(await saved(), "The completed campaign profile disappeared during chapter replay.");
    await click(58, 41);
    await delay(370);
    console.log("WEB all five chapter clues opened from the completed journal and returned after Escape.");
}

async function checkBrassbell() {
    const board = async (x, y, width, height) => {
        const snap = await command("Page.captureScreenshot", {format: "png", captureBeyondViewport: false});
        const url = JSON.stringify("data:image/png;base64," + snap.data);
        return evaluate(`(async () => {
            const image = new Image();
            image.src = ${url};
            await image.decode();
            const surface = new OffscreenCanvas(${width}, ${height});
            const pen = surface.getContext('2d');
            pen.drawImage(image, -${x}, -${y});
            let hash = 2166136261;
            for (const value of pen.getImageData(0, 0, ${width}, ${height}).data)
                hash = Math.imul(hash ^ value, 16777619);
            return hash;
        })()`);
    };
    await installProfile("turntable");
    await load();
    await key("Enter", "Enter", 13);
    await delay(950);
    const initial = await board(250, 275, 175, 185);
    await key("d", "KeyD", 68);
    await delay(350);
    assert.notEqual(await board(250, 275, 175, 185), initial, "Keyboard did not align the turntable.");
    await capture("great-turntable");
    await click(104, 626);
    await delay(650);
    const aligned = await board(250, 275, 175, 185);
    await click(331, 324);
    await delay(1050);
    assert.notEqual(await board(250, 275, 175, 185), aligned, "The live bridge did not change exits.");
    console.log("WEB The Great Turntable changed exits during planning and dispatch.");

    await installProfile("market");
    await load();
    await key("Enter", "Enter", 13);
    await delay(950);
    await click(103, 626);
    await delay(550);
    const still = await board(600, 222, 178, 70);
    await delay(900);
    assert.notEqual(await board(600, 222, 178, 70), still, "The market crowd did not animate after dispatch began.");
    await capture("night-market");
    console.log("WEB Night Market Mayhem rendered and its market activity advanced during dispatch.");

    await installProfile("archive");
    await load();
    await key("Enter", "Enter", 13);
    await delay(850);
    const lampColors = () => regionColors([685, 165, 297, 282], [0xf8c37a]);
    const [unlisted] = await lampColors();
    await click(104, 626);
    await retry(async () => {
        const [lit] = await lampColors();
        return lit > unlisted + 16;
    }, "The exported archive yard did not light the hidden platform after the train stamped its ticket.", 24000);
    await capture("brassbell-archive");
    console.log("WEB The Impossible Timetable illuminated the hidden platform after the first archive call.");
}

async function regionColors(area, palette, tolerance = 0) {
    const { data } = await command("Page.captureScreenshot", { format: "png", captureBeyondViewport: false });
    const url = JSON.stringify("data:image/png;base64," + data);
    return evaluate(`(async () => {
        const image = new Image();
        image.src = ${url};
        await image.decode();
        const [x, y, width, height] = ${JSON.stringify(area)};
        const palette = ${JSON.stringify(palette)};
        const tolerance = ${tolerance};
        const surface = new OffscreenCanvas(width, height);
        const pen = surface.getContext('2d');
        pen.drawImage(image, -x, -y);
        const pixels = pen.getImageData(0, 0, surface.width, surface.height).data;
        const hits = palette.map(() => 0);
        for (let offset = 0; offset < pixels.length; offset += 4) {
            const rgb = pixels[offset] << 16 | pixels[offset + 1] << 8 | pixels[offset + 2];
            const index = tolerance === 0 ? palette.indexOf(rgb) : palette.findIndex(color =>
                Math.abs(pixels[offset] - (color >> 16)) <= tolerance &&
                Math.abs(pixels[offset + 1] - (color >> 8 & 255)) <= tolerance &&
                Math.abs(pixels[offset + 2] - (color & 255)) <= tolerance);
            if (index !== -1) hits[index]++;
        }
        return hits;
    })()`);
}

async function checkFogbrook() {
    const bridgeColors = () => regionColors([545, 75, 245, 300], [0x926e4e, 0x9f5756]);
    await installProfile("bridge");
    await load();
    await key("Enter", "Enter", 13);
    await delay(850);
    const [loweredLeaf, loweredHull] = await bridgeColors();
    await click(104, 626);
    await retry(async () => {
        const [leaf, hull] = await bridgeColors();
        return leaf > loweredLeaf + 24 && hull > loweredHull + 5;
    }, "The exported river frame never showed the raised span and boat together.", 15000);
    await capture("fogbrook-bridge");
    await retry(async () => {
        const [leaf, hull] = await bridgeColors();
        return leaf <= loweredLeaf + 4 && hull <= loweredHull + 4;
    }, "The exported river frame did not return to the train window.", 15000);
    console.log("WEB Fogbrook raised the bridge for the captain, then lowered it for rail service.");
}

async function checkFrostpeak() {
    const statusColors = () => regionColors([410, 75, 290, 115], [0xd6edd0, 0xffcf80]);
    await installProfile("frostpeak");
    await load();
    await key("Enter", "Enter", 13);
    await delay(850);
    const [clear, planningGold] = await statusColors();
    assert(clear > 8, "The initial tunnel availability badge did not render.");
    await click(104, 626);
    await retry(async () => {
        const [green, gold] = await statusColors();
        return green < clear / 2 && gold > planningGold + 8;
    }, "The tunnel availability badge did not show the approaching service's reservation.", 16000);
    await capture("frostpeak-tunnel");
    // The next mail service queues for E as the freight clears. Set E for its
    // depot approach after the freight is committed to the tunnel.
    await delay(6100);
    await key("d", "KeyD", 68);
    await delay(250);
    await key("d", "KeyD", 68);
    await retry(async () => {
        const [green] = await statusColors();
        return green >= clear / 2;
    }, "The tunnel remained marked reserved after the freight and depot approach cleared.", 27000);
    console.log("WEB Frostpeak's tunnel badge changed from clear to reserved and back during live dispatch.");
}

async function checkStormwatch() {
    const workshopColors = () => regionColors([670, 270, 290, 260], [0x68d3b1]);
    await installProfile("brigade");
    await load();
    await key("Enter", "Enter", 13);
    await delay(850);
    await click(1227, 752);
    await delay(300);
    await click(104, 723);
    await key("3", "Digit3", 51);
    await retry(async () => {
        const [restored] = await workshopColors();
        return restored > 18;
    }, "The exported workshop did not switch to its restored windows after the brigade's two calls.", 30000);
    await capture("stormworkshop");
    console.log("WEB The brigade visited the hydrant and the workshop changed to its restored appearance during dispatch.");
}

async function checkHeartline() {
    const firstLamp = () => regionColors([850, 125, 104, 123], [0xf2d99d]);
    await installProfile("heartline");
    await load();
    await key("Enter", "Enter", 13);
    await delay(850);
    await click(1227, 752);
    await delay(300);
    await click(104, 723);
    await key("3", "Digit3", 51);
    await retry(async () => {
        const [lit] = await firstLamp();
        return lit > 18;
    }, "The first restored station lamp did not render after the maintenance arrival.", 30000);
    await capture("heartline-power");
    console.log("WEB The maintenance tender reached Dark Hollow and lit its working station lamp.");
}

try {
    const port = await retry(async () => Number((await readFile(join(scratch, "DevToolsActivePort"), "utf8")).split(/\r?\n/)[0]),
        "Chrome did not expose a debugging endpoint.");
    const tab = await retry(async () => {
        const tabs = await (await fetch("http://127.0.0.1:" + port + "/json/list")).json();
        return tabs.find(({ type }) => type === "page");
    }, "Chrome did not open a test page.");
    socket = new WebSocket(tab.webSocketDebuggerUrl);
    await new Promise((open, fail) => {
        socket.addEventListener("open", open, { once: true });
        socket.addEventListener("error", fail, { once: true });
    });
    socket.addEventListener("message", ({ data }) => {
        const message = JSON.parse(data);
        if (message.id && outstanding.has(message.id)) {
            const request = outstanding.get(message.id);
            outstanding.delete(message.id);
            if (message.error) request.reject(new Error(message.error.message));
            else request.resolve(message.result);
        }
        if (message.method === "Runtime.exceptionThrown") gameErrors.push(message.params.exceptionDetails.text);
        if (message.method === "Page.screencastFrame") {
            const frame = message.params;
            if (frame.metadata.timestamp) captured.push({ at: frame.metadata.timestamp, jpeg: frame.data });
            command("Page.screencastFrameAck", { sessionId: frame.sessionId }).catch(() => {});
        }
        if (message.method === "Runtime.consoleAPICalled" && message.params.type === "error") {
            gameErrors.push(message.params.args.map((arg) => arg.value || arg.description).join(" "));
        }
    });
    await command("Page.enable");
    await command("Runtime.enable");
    await command("Page.addScriptToEvaluateOnNewDocument", { source: [
        "window.switchyardAudioContexts = [];",
        "if (window.AudioContext) {",
        "  const BrowserAudio = window.AudioContext;",
        "  window.AudioContext = class extends BrowserAudio {",
        "    constructor(...args) { super(...args); window.switchyardAudioContexts.push(this); }",
        "  };",
        "}",
    ].join("\n") });
    await viewport(1280, 800, false);
    await load();
    if (upgrade) {
        await checkLegacyUpgrade();
    } else if (workshopOnly) {
        await checkWorkshop();
    } else if (lifecycleOnly) {
        await checkLayoutAndLifecycle(tab.id);
    } else if (diorama) {
        await checkDiorama(tab.id);
    } else if (localePreview) {
        await checkPersian();
    } else if (keyboardPreview) {
        await checkKeyboard();
    } else if (finalePreview) {
        await checkFinale();
    } else if (brassbellPreview) {
        await checkBrassbell();
    } else if (fogbrookPreview) {
        await checkFogbrook();
    } else if (frostpeakPreview) {
        await checkFrostpeak();
    } else if (stormwatchPreview) {
        await checkStormwatch();
    } else if (heartlinePreview) {
        await checkHeartline();
    } else {
        if (portalPreview) {
            await retry(() => evaluate("window.CrazyGames?.SDK?.environment === 'local'"),
                "CrazyGames SDK local mode could not be reached.", 16000);
            console.log("PORTAL SDK reports local preview mode.");
        }
        await capture("main-menu");
        await key("Enter", "Enter", 13);
        await delay(1300);
        await capture("first-whistle");
        const fps = await evaluate("new Promise((done) => { let start = 0; let frames = 0; function frame(t) { if (!start) start = t; else frames++; if (t - start >= 1250) done(Math.round(frames * 1000 / (t - start))); else requestAnimationFrame(frame); } requestAnimationFrame(frame); })");
        console.log("WEB desktop browser animation scheduling: " + fps + " rAF callbacks/s.");
        if (!smokeOnly) {
            await retry(() => evaluate("window.switchyardAudioContexts.some(context => context.state === 'running')"),
                "Browser audio did not enter running state after the user gesture.", 4000);
            console.log("WEB audio context activated after the menu input.");
            if (record) {
                await command("Page.startScreencast", { format: "jpeg", quality: 85, maxWidth: 1080, everyNthFrame: 2 });
            }
            await click(408, 624);
            await click(108, 624);
            await retry(mailIsPastTheTurnout, "The mail engine did not move past the first turnout.", 25000);
            await key("d", "KeyD", 68);
            await retry(saved, "A completed story shift did not persist to IndexedDB.", 28000);
            await capture("shift-report");
            if (record) {
                await command("Page.stopScreencast");
                await writePreview();
            }
            await load();
            assert(await saved(), "The save file disappeared after reload.");
            await capture("continue-after-reload");
        }
        await viewport(844, 390, true);
        await load();
        const mobileMenu = await capture("mobile-landscape");
        if (!smokeOnly) {
            await touch(110, 250);
            await delay(800);
            assert.notEqual(await capture("mobile-touch"), mobileMenu, "Landscape touch did not change the rendered screen.");
        }
        await viewport(390, 844, true);
        await capture("mobile-portrait");
        assert.match(await evaluate("getComputedStyle(document.body,'::after').content"), /Rotate/);
        console.log("WEB Chrome load, render, keyboard and portrait notice verified." +
            (smokeOnly ? "" : " Shift clear and IndexedDB persistence verified after reload."));
    }
    assert.deepEqual(gameErrors.filter((error) => /SCRIPT ERROR|RuntimeError|fatal|Uncaught/i.test(error)), []);
} catch (error) {
    if (socket?.readyState === WebSocket.OPEN) {
        if (process.argv.includes("--diagnostic")) {
            const screen = await command("Page.captureScreenshot", {format: "webp", quality: 88}).catch(() => null);
            if (screen) await writeFile(join(root, ".scratch", "web-failure.webp"), Buffer.from(screen.data, "base64"));
        }
        console.error("Browser status:", await evaluate(`({
            page: location.pathname, title: document.title, ready: document.readyState,
            canvas: document.querySelector('canvas')?.width, progress: document.querySelector('#status-progress')?.value,
            notice: document.querySelector('#status-notice')?.innerText, loading: Boolean(document.querySelector('#status')),
        })`).catch(() => "unavailable"));
        if (gameErrors.length) console.error(gameErrors);
    }
    throw error;
} finally {
    if (socket?.readyState === WebSocket.OPEN) {
        await Promise.race([command("Browser.close").catch(() => {}), browserExited, delay(1800)]);
    }
    socket?.close();
    for (const request of outstanding.values()) request.reject(new Error("Chrome test closed."));
    outstanding.clear();
    await Promise.race([browserExited, delay(4000)]);
    if (browser.exitCode === null && browser.pid) {
        const killer = spawn("taskkill.exe", ["/PID", String(browser.pid), "/T", "/F"], { windowsHide: true, stdio: "ignore" });
        await new Promise((done) => { killer.once("error", done); killer.once("exit", done); });
        await Promise.race([browserExited, delay(4000)]);
    }
    server.closeAllConnections();
    await new Promise((done) => server.close(done));
    if (dirname(scratch) === scratchRoot && scratch.startsWith(scratchPrefix)) {
        await rm(scratch, { recursive: true, force: true, maxRetries: 12, retryDelay: 250 });
    }
}
