// A headless browser that a test tells what to do. It gets a profile of its own in dir, listens on this machine only, and can't
// reach any other: the machine's settings can have it load extensions, which change pages, and no test needs the network.
//
//   launch(kind, binary, dir, text) -> { open(url), size(w, h), run(expression), pointer(x, y, pressed), release(x, y), so(words),
//     picture(), said(asked), end() }; kind: chromium or firefox; text: how large the person wants text, 16 if they didn't say
import { spawn } from "node:child_process";
import fs from "node:fs";

const env = { ...process.env };
// Set for other programs; a browser with libraries of its own can only load them wrongly.
delete env.LD_LIBRARY_PATH;
delete env.LD_PRELOAD;

export async function launch(kind, binary, dir, TEXT) {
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

	const kill = () => { if (child && child.exitCode === null && child.signalCode === null) child.kill("SIGKILL"); };
	let browser;
	try { browser = await (kind === "firefox" ? firefox : chromium)(); } catch (error) { kill(); throw error; }
	browser.end = async () => {
		child.removeAllListeners("exit");
		const ended = new Promise((resolve) => child.once("exit", resolve));
		browser.close().catch(() => {});
		await Promise.race([ended, Bun.sleep(5000)]);
		kill();
	};
	return browser;
}
