// Says where a headless browser draws what is in pages, for tests/page_test.lua:
//
//   bun tests/browser.js chromium|firefox BINARY DIR FONT
//
// DIR/jobs: a line for each job, with tabs between: the name of its result, the page (a file in DIR), width and height of the
// window, what the person does (none, hover, press, click or focus), where the pointer is for that (x, y), the id of what gets the
// focus, what else is so (dark, still, no_hover), its name and "painted" if there has to be a picture of it, too, DIR/NAME.png. DIR/NAME.out: a line for each painted box and each line of text, as page_test reads
// them. DIR/NAME.so: what is hovered, pressed and focused in the page. The browser gets a profile of its own in DIR and listens on this machine only. It can't reach any other: the
// machine's settings can have it load extensions, which change pages, and nothing here needs the network.
import { spawn } from "node:child_process";
import fs from "node:fs";

const [kind, binary, dir, font] = process.argv.slice(2);
// How large the person wants text, 16 if they didn't say.
const TEXT = +fs.readFileSync(dir + "/text", "utf8");

const server = Bun.serve({ hostname: "127.0.0.1", port: 0, async fetch(request) {
	const name = new URL(request.url).pathname.slice(1);
	const file = Bun.file(name === "font" ? font : `${dir}/${name}`);
	return await file.exists() ? new Response(file) : new Response("", { status: 404 });
} });

// Runs in the page.
function measure() {
	const out = [], f = (v) => v.toFixed(3);
	const color = (text) => {
		const [r, g, b, a = 1] = text.match(/[\d.]+/g).map(Number);
		return (((Math.round(a * 255) << 24 | r << 16 | g << 8 | b) >>> 0).toString(16)).padStart(8, "0");
	};
	const NONE = "00000000", canvas = color(getComputedStyle(document.body).backgroundColor);
	for (const el of [document.body, ...document.body.querySelectorAll("*")]) {
		// What isn't open has no boxes.
		if (el.closest("thead") || !el.getClientRects().length) continue;
		const s = getComputedStyle(el), r = el.getBoundingClientRect();
		let fill = color(s.backgroundColor);
		const line = parseFloat(s.borderTopWidth) > 0 ? color(s.borderTopColor) : NONE, ring = s.outlineStyle === "solid" ? color(s.outlineColor) : NONE;
		// The header only hides what is scrolled below it.
		if (el.tagName === "HEADER" && fill === canvas) fill = NONE;
		if (r.width > 0 && r.height > 0 && (fill !== NONE || line !== NONE || ring !== NONE)) {
			out.push(["box", el.tagName.toLowerCase() + "." + el.className, f(r.x), f(r.y), f(r.width), f(r.height), fill, line, ring, f(parseFloat(s.borderTopLeftRadius))]);
		}
		if (el.tagName === "IMG") {
			// As large as it fits between its borders and the room inside them.
			const [t, , b, l] = ["Top", "Right", "Bottom", "Left"].map((side) => parseFloat(s[`padding${side}`]) + parseFloat(s[`border${side}Width`]));
			const w = r.width - l - parseFloat(s.paddingRight) - parseFloat(s.borderRightWidth), h = r.height - t - b;
			const by = Math.min(w / el.naturalWidth, h / el.naturalHeight), wide = el.naturalWidth * by, high = el.naturalHeight * by;
			if (by > 0) out.push(["picture", "", f(r.x + l + (w - wide) / 2), f(r.y + t + (h - high) / 2), f(wide), f(high)]);
		}
		// Where a browser writes what is chosen, it doesn't say.
		if (el.closest("select")) continue;
		for (const n of el.childNodes) {
			if (n.nodeType !== 3 || !n.data.trim()) continue;
			// Lines, from where each letter is.
			const range = document.createRange(), lines = [];
			// Marks of direction have no width and no place of their own.
			let marks = "";
			for (let i = 0; i < n.length; i++) {
				if (/\s/.test(n.data[i])) { if (lines.length) lines.at(-1).text += n.data[i]; continue; }
				range.setStart(n, i);
				range.setEnd(n, i + 1);
				const b = range.getBoundingClientRect();
				if (!b.width) { marks += n.data[i]; continue; }
				let on = lines.at(-1);
				if (!on || Math.abs(b.top - on.y) > 3) lines.push(on = { text: "", x: Infinity, right: -Infinity, y: b.top, h: b.height });
				on.text += marks + n.data[i];
				marks = "";
				on.x = Math.min(on.x, b.left);
				on.right = Math.max(on.right, b.right);
			}
			for (const l of lines) out.push(["text", l.text.trim(), f(l.x), f(l.y + l.h / 2), f(l.right - l.x), f(parseFloat(s.fontSize)), color(s.color)]);
		}
	}
	return out.map((one) => one.join("\t")).join("\n");
}
const MEASURE = `(${measure})()`;
// For people who wonder why something looks as it does.
const SO = `[...["hover", "active", "focus", "focus-visible"].map((so) => so + ": " + ([...document.querySelectorAll(":" + so)]
	.map((el) => el.tagName.toLowerCase() + (el.id && "#" + el.id)).join(" ") || "nothing")), document.visibilityState, document.hasFocus() ? "with the focus" : "without the focus"].join(", ")`;
// What is hovered can take a frame to be so.
const PAINTED = "new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => done(true))))";
const READY = `document.fonts.load("16px same").then(() => document.fonts.ready).then(() => document.fonts.check("16px same"))`;
// The id of a check is that of its label, and so on. A page would be scrolled sideways to what sticks out because it's turned.
const focus = (id) => `{
	const at = document.getElementById(${JSON.stringify(id)});
	(at.matches("label, fieldset, details") ? at.querySelector(":scope > summary") ?? at.querySelector("input:checked") ?? at.querySelector("input") : at).focus({ focusVisible: true, preventScroll: true });
}`;

const env = { ...process.env };
// Set for other programs; a browser with libraries of its own can only load them wrongly.
delete env.LD_LIBRARY_PATH;
delete env.LD_PRELOAD;

let child;
function start(args, ready) {
	child = spawn(binary, args, { stdio: ["ignore", "ignore", "pipe"], env });
	return new Promise((resolve, reject) => {
		let said = "";
		child.stderr.on("data", (bytes) => {
			said += bytes;
			const found = ready.exec(said);
			if (found) resolve(found[1]);
		});
		child.on("error", reject);
		child.on("exit", (code) => reject(new Error(`${kind} ended with ${code}: ${said.slice(-2000)}`)));
	});
}

async function connect(url) {
	const ws = new WebSocket(url), waiting = new Map();
	await new Promise((resolve, reject) => { ws.onopen = resolve; ws.onerror = () => reject(new Error("can't connect to " + url)); });
	const events = [];
	ws.onmessage = (message) => {
		const m = JSON.parse(message.data), one = waiting.get(m.id);
		if (!one) return events.forEach((listen) => listen(m));
		waiting.delete(m.id);
		if (m.error) one.reject(new Error(one.method + ": " + JSON.stringify(m.error) + (m.message ?? ""))); else one.resolve(m.result);
	};
	let id = 0;
	const send = (method, params = {}, more = {}) => new Promise((resolve, reject) => {
		waiting.set(++id, { resolve, reject, method });
		ws.send(JSON.stringify({ id, method, params, ...more }));
	});
	return { send, events };
}

// Each: open(url), size(w, h), run(expression), pointer(x, y, pressed), so(words), close().
async function chromium() {
	const url = await start(["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${dir}/profile-chromium`, "--no-first-run",
		`--blink-settings=defaultFontSize=${TEXT}`, "--no-default-browser-check", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1", "--font-render-hinting=none",
		// Port 9 discards what it gets, if there is anything. A browser doesn't use it for the addresses of this machine.
		"--proxy-server=127.0.0.1:9",
		"about:blank"], /DevTools listening on (ws:\/\/\S+)/);
	const { send, events } = await connect(url);
	const { targetId } = await send("Target.createTarget", { url: "about:blank" });
	const { sessionId } = await send("Target.attachToTarget", { targetId, flatten: true });
	const page = (method, params) => send(method, params, { sessionId });
	await page("Page.enable");
	let loaded, touch = false, w = 800, h = 600;
	events.push((m) => { if (m.method === "Page.loadEventFired") loaded?.(); });
	const size = () => page("Emulation.setDeviceMetricsOverride", { width: w, height: h, deviceScaleFactor: 1, mobile: touch });
	return {
		async open(address) {
			const done = new Promise((resolve) => { loaded = resolve; });
			await page("Page.navigate", { url: address });
			await done;
		},
		size(width, height) { [w, h] = [width, height]; return size(); },
		async run(expression) {
			const r = await page("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
			if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
			return r.result.value;
		},
		async pointer(x, y, pressed) {
			await page("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
			if (pressed) await page("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", buttons: 1, clickCount: 1 });
		},
		async release(x, y) { await page("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 }); },
		async so(words) {
			await page("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: words.includes("dark") ? "dark" : "light" },
				{ name: "prefers-reduced-motion", value: words.includes("still") ? "reduce" : "no-preference" }] });
			touch = words.includes("no_hover");
			await page("Emulation.setTouchEmulationEnabled", { enabled: touch });
			await size();
		},
		picture: async () => (await page("Page.captureScreenshot", { format: "png" })).data,
		// All that there is for a screen reader, in order, as page_test writes what a window says.
		async said() {
			const { nodes } = await page("Accessibility.getFullAXTree"), by = new Map(nodes.map((n) => [n.nodeId, n])), out = [];
			const go = (n) => {
				const so = Object.fromEntries((n.properties ?? []).map((p) => [p.name, p.value.value]));
				if (!n.ignored) out.push([n.role.value, n.name?.value ?? "", n.value?.value ?? "", so.checked ?? "", so.expanded ?? "", so.selected ? "selected" : "",
					so.disabled ? "disabled" : "", so.focused ? "focused" : ""].map((s) => String(s).replace(/\s+/g, " ")).join("\t"));
				for (const id of n.childIds) go(by.get(id));
			};
			go(nodes[0]);
			return out;
		},
		close: () => send("Browser.close"),
	};
}

// What page_test calls the same.
const ALSO = { textbox: ["textbox", "searchbox"], img: ["image"] };

async function firefox() {
	const profile = `${dir}/profile-firefox`;
	fs.mkdirSync(profile, { recursive: true });
	const prefs = { "browser.shell.checkDefaultBrowser": false, "browser.startup.homepage_override.mstone": "ignore",
		"datareporting.policy.dataSubmissionEnabled": false, "toolkit.telemetry.reportingpolicy.firstRun": false, "app.update.enabled": false,
		"network.proxy.type": 1, "network.proxy.http": "127.0.0.1", "network.proxy.http_port": 9, "network.proxy.ssl": "127.0.0.1",
		"network.proxy.ssl_port": 9,
		// Bars that take up no room, as in Chromium, where there is none.
		"widget.gtk.overlay-scrollbars.enabled": true, "ui.useOverlayScrollbars": 1,
		"font.size.variable.x-western": TEXT, "layout.css.devPixelsPerPx": "1.0", "layout.css.prefers-color-scheme.content-override": 1,
		"ui.systemUsesDarkTheme": 0, "browser.theme.content-theme": 1, "browser.theme.toolbar-theme": 1 };
	fs.writeFileSync(profile + "/user.js", Object.entries(prefs).map(([k, v]) => `user_pref(${JSON.stringify(k)}, ${JSON.stringify(v)});`).join("\n"));
	const url = await start(["--headless", "--no-remote", "--profile", profile, "--remote-debugging-port=0"], /WebDriver BiDi listening on (ws:\/\/\S+)/);
	const { send } = await connect(url + "/session");
	await send("session.new", { capabilities: {} });
	const { context } = await send("browsingContext.create", { type: "window" });
	await send("browsingContext.activate", { context });
	return {
		open: (address) => send("browsingContext.navigate", { context, url: address, wait: "complete" }),
		size: (width, height) => send("browsingContext.setViewport", { context, viewport: { width, height } }),
		async run(expression) {
			const r = await send("script.evaluate", { expression, target: { context }, awaitPromise: true });
			if (r.type === "exception") throw new Error(r.exceptionDetails.text);
			return r.result.value;
		},
		pointer: (x, y, pressed) => send("input.performActions", { context, actions: [{ type: "pointer", id: "mouse", parameters: { pointerType: "mouse" },
			actions: [{ type: "pointerMove", x: Math.round(x), y: Math.round(y) }, ...pressed ? [{ type: "pointerDown", button: 0 }] : []] }] }),
		release: () => send("input.releaseActions", { context }),
		async so(words) { if (words.length) throw new Error("Firefox can't be told what the person wants"); },
		picture: async () => (await send("browsingContext.captureScreenshot", { context })).data,
		// It only answers how many there are with a role and a name, or with a role.
		async said(asked) {
			const out = [], count = async (value) => (await send("browsingContext.locateNodes", { context, locator: { type: "accessibility", value } })).nodes.length;
			for (const one of new Set(asked.flatMap((line) => { const [role, name = ""] = line.split("\t"); return [role + "\t" + name, role + "\t"]; }))) {
				const [role, name] = one.split("\t");
				let n = 0;
				for (const r of ALSO[role] ?? [role]) n += await count(name ? { role: r, name } : { role: r });
				// It has no role to ask for what unfolds something.
				if (role === "button") n += await this.run(`[...(document.querySelector(":modal") ?? document).querySelectorAll("summary")].filter((el) => ${JSON.stringify(name)} === "" || el.textContent.trim() === ${JSON.stringify(name)}).length`);
				out.push(one + "\t" + n);
			}
			return out;
		},
		close: () => send("browser.close"),
	};
}

let failed = 0;
try {
	const browser = await (kind === "firefox" ? firefox : chromium)();
	let open, touched = false, before = "";
	for (const job of fs.readFileSync(dir + "/jobs", "utf8").trim().split("\n")) {
		const [name, file, w, h, action, x, y, id, words, , more] = job.split("\t");
		if (words !== before) await browser.so(words.split(" ").filter(Boolean));
		await browser.size(+w, +h);
		// Where no thing reaches: page_test only takes pages that end above it. It can't be where a thing may be, as Firefox can send
		// where the pointer was to a page that is opened later.
		const away = () => browser.pointer(w - 1, h - 1, false);
		if (file !== open || touched || words !== before) {
			// Where the pointer still is from the last job would count, too.
			await away();
			await browser.open(`http://127.0.0.1:${server.port}/${file}`);
			if (!await browser.run(READY)) throw new Error("the font wasn't loaded");
		}
		[open, before, touched] = [file, words, action !== "none"];
		if (action === "focus") await browser.run(focus(id));
		else if (action !== "none") await browser.pointer(+x, +y, action === "press" || action === "click");
		if (action === "click") {
			await browser.release(+x, +y);
			// A window knows of nothing hovered that is behind what is open.
			await away();
		}
		// Firefox then shows late, or not at all, what an action changes.
		if (await browser.run("document.visibilityState") !== "visible") throw new Error("something is in front of the page, so it's hidden");
		if (action !== "none") await browser.run(PAINTED);
		fs.writeFileSync(`${dir}/${name}.out`, await browser.run(MEASURE) + "\n");
		fs.writeFileSync(`${dir}/${name}.so`, await browser.run(SO));
		if (more === "painted") fs.writeFileSync(`${dir}/${name}.png`, Buffer.from(await browser.picture(), "base64"));
		if (more === "said") {
			const asked = fs.readFileSync(`${dir}/${name}.ask`, "utf8").split("\n");
			fs.writeFileSync(`${dir}/${name}.said`, (await browser.said(asked)).join("\n"));
		}
		if (action === "press") await browser.release(+x, +y);
	}
	child.removeAllListeners("exit");
	const ended = new Promise((resolve) => child.once("exit", resolve));
	browser.close().catch(() => {});
	await Promise.race([ended, Bun.sleep(5000)]);
} catch (error) {
	console.error(error.message);
	failed = 1;
}
if (child && child.exitCode === null && child.signalCode === null) child.kill("SIGKILL");
process.exit(failed);
