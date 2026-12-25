// A browser without a window that is told what a person does: real keys and presses, not calls of functions.
//
//   const browser = await start(binary, directory of its new profile)
//   await browser.open(address, width, height)
//   await browser.evaluate(expression) -> its value, as JSON has it
//   await browser.press("ctrl+shift+z"), browser.type("text")
//   await browser.click(x, y, { button, count, ctrl, shift }); button: "left" or "right"
//   await browser.wheel(x, y, pixels down)
//   await browser.close()
//
// Firefox is spoken to by WebDriver BiDi, all others by the DevTools protocol. Both listen on this machine only, and neither
// can reach any other: the machine's settings can have a browser load extensions, which change pages and open tabs in front
// of ours, and a page in the background hardly gets any frames.
import { spawn } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

// Name: [key, code, number of it in the DevTools protocol, BiDi's own character for it].
const KEYS = {
	up: ["ArrowUp", "ArrowUp", 38, "\uE013"], down: ["ArrowDown", "ArrowDown", 40, "\uE015"], left: ["ArrowLeft", "ArrowLeft", 37, "\uE012"],
	right: ["ArrowRight", "ArrowRight", 39, "\uE014"], page_up: ["PageUp", "PageUp", 33, "\uE00E"], page_down: ["PageDown", "PageDown", 34, "\uE00F"],
	home: ["Home", "Home", 36, "\uE011"], end: ["End", "End", 35, "\uE010"], enter: ["Enter", "Enter", 13, "\uE007"],
	escape: ["Escape", "Escape", 27, "\uE00C"], tab: ["Tab", "Tab", 9, "\uE004"], backspace: ["Backspace", "Backspace", 8, "\uE003"],
	delete: ["Delete", "Delete", 46, "\uE017"], space: [" ", "Space", 32, " "], f2: ["F2", "F2", 113, "\uE032"],
	menu: ["ContextMenu", "ContextMenu", 93, null], f10: ["F10", "F10", 121, "\uE03A"],
};
const HELD = { ctrl: ["Control", "ControlLeft", 17, "\uE009", 2], shift: ["Shift", "ShiftLeft", 16, "\uE008", 8], alt: ["Alt", "AltLeft", 18, "\uE00A", 1] };

function split(combo) {
	const names = combo.split("+");
	const name = names.pop();
	return { name, held: names.map((one) => HELD[one]) };
}

/** A connection that numbers what it asks. */
async function connect(address) {
	const socket = new WebSocket(address);
	await new Promise((good, bad) => { socket.onopen = good; socket.onerror = () => bad(new Error(`no connection to ${address}`)); });
	const waiting = new Map(), heard = new Set();
	let last = 0;
	socket.onmessage = ({ data }) => {
		const said = JSON.parse(data);
		for (const hear of heard) hear(said);
		const wait = waiting.get(said.id);
		waiting.delete(said.id);
		if (said.error) wait?.bad(new Error(`${JSON.stringify(said.error)} ${said.message ?? ""}`));
		else wait?.good(said.result);
	};
	return {
		ask: (method, params = {}, more = {}) => new Promise((good, bad) => {
			waiting.set(++last, { good, bad });
			socket.send(JSON.stringify({ id: last, method, params, ...more }));
		}),
		heard, close: () => socket.close(),
	};
}

async function until(get) {
	for (let i = 0; i < 300; i++) {
		const got = get();
		if (got) return got;
		await new Promise((go_on) => setTimeout(go_on, 50));
	}
	throw new Error("the browser didn't start");
}

function launch(binary, options) {
	const child = spawn(binary, options, { stdio: ["ignore", "ignore", "pipe"], detached: true });
	let said = "";
	child.stderr.on("data", (part) => (said += part));
	return {
		said: () => said,
		// The browser has processes of its own, all in the group that it leads.
		end: () => { try { process.kill(-child.pid, "SIGKILL"); } catch {} },
	};
}

async function start_firefox(binary, profile) {
	// Port 9 discards what it gets, if there is anything. Addresses of this machine don't go there.
	const settings = { "network.proxy.type": 1, "network.proxy.http": "127.0.0.1", "network.proxy.http_port": 9, "network.proxy.ssl": "127.0.0.1",
		"network.proxy.ssl_port": 9, "datareporting.policy.dataSubmissionEnabled": false, "app.update.enabled": false };
	writeFileSync(join(profile, "user.js"), Object.entries(settings).map(([name, value]) => `user_pref("${name}", ${JSON.stringify(value)});\n`).join(""));
	const child = launch(binary, ["--headless", "--no-remote", "--remote-debugging-port", "0", "--profile", profile, "about:blank"]);
	try {
		const address = await until(() => /WebDriver BiDi listening on (ws:\/\/\S+)/.exec(child.said())?.[1]);
		const { ask, heard, close } = await connect(`${address}/session`);
		await ask("session.new", { capabilities: {} });
		await ask("session.subscribe", { events: ["log.entryAdded"] });
		// The window that it begins with doesn't always count as the active one, and then a page isn't told of the focus.
		const { context } = await ask("browsingContext.create", { type: "window" });
		const act = (actions) => ask("input.performActions", { context, actions });
		const key = (type, value) => ({ type, value });
		const problems = [];
		heard.add(({ method, params }) => { if (method === "log.entryAdded" && params.level === "error") problems.push(params.text); });
		return {
			problems,
			open: async (url, width, height) => {
				await ask("browsingContext.setViewport", { context, viewport: { width, height } });
				await ask("browsingContext.navigate", { context, url, wait: "complete" });
			},
			evaluate: async (expression) => {
				const { result, exceptionDetails } = await ask("script.evaluate", { expression: `(async () => JSON.stringify(await (${expression})))()`,
					target: { context }, awaitPromise: true });
				if (exceptionDetails) throw new Error(exceptionDetails.text);
				return result.value === undefined ? undefined : JSON.parse(result.value);
			},
			press: (combo) => {
				const { name, held } = split(combo);
				const value = KEYS[name]?.[3] ?? name;
				return act([{ type: "key", id: "keys", actions: [...held.map((one) => key("keyDown", one[3])), key("keyDown", value), key("keyUp", value),
					...held.reverse().map((one) => key("keyUp", one[3]))] }]);
			},
			type: (text) => act([{ type: "key", id: "keys", actions: [...text].flatMap((one) => [key("keyDown", one), key("keyUp", one)]) }]),
			click: (x, y, { button = "left", count = 1, ctrl = false, shift = false } = {}) => {
				const held = [...ctrl ? [HELD.ctrl] : [], ...shift ? [HELD.shift] : []], number = button === "left" ? 0 : 2;
				const presses = Array.from({ length: count }, () => [{ type: "pointerDown", button: number }, { type: "pointerUp", button: number }]).flat();
				const pauses = [{ type: "pause" }, ...presses.map(() => ({ type: "pause" }))];
				return act([{ type: "key", id: "keys", actions: [...held.map((one) => key("keyDown", one[3])), ...pauses, ...held.map((one) => key("keyUp", one[3]))] },
					{ type: "pointer", id: "mouse", actions: [...held.map(() => ({ type: "pause" })), { type: "pointerMove", x: Math.round(x), y: Math.round(y) }, ...presses] }]);
			},
			move: (x, y) => act([{ type: "pointer", id: "mouse", actions: [{ type: "pointerMove", x: Math.round(x), y: Math.round(y) }] }]),
			tap: (x, y) => act([{ type: "pointer", id: "finger", parameters: { pointerType: "touch" }, actions: [{ type: "pointerMove", x: Math.round(x), y: Math.round(y) },
				{ type: "pointerDown", button: 0 }, { type: "pointerUp", button: 0 }] }]),
			wheel: (x, y, by) => act([{ type: "wheel", id: "wheel", actions: [{ type: "scroll", x, y, deltaX: 0, deltaY: by }] }]),
			close: () => { close(); child.end(); },
		};
	} catch (error) {
		child.end();
		throw error;
	}
}

async function start_chromium(binary, profile) {
	const child = launch(binary, ["--headless", "--disable-gpu", "--no-first-run", "--disable-background-networking", "--disable-component-update", "--proxy-server=127.0.0.1:9",
		"--remote-debugging-port=0", `--user-data-dir=${profile}`, "about:blank"]);
	try {
		const file = join(profile, "DevToolsActivePort");
		const [port, path] = await until(() => { const lines = existsSync(file) && readFileSync(file, "utf8").split("\n"); return lines && lines[1] && lines; });
		const { ask: ask_all, heard, close } = await connect(`ws://127.0.0.1:${port}${path}`);
		const { targetInfos } = await ask_all("Target.getTargets");
		const { targetId } = targetInfos.find(({ type }) => type === "page");
		const { sessionId } = await ask_all("Target.attachToTarget", { targetId, flatten: true });
		const ask = (method, params) => ask_all(method, params, { sessionId });
		const problems = [];
		heard.add(({ method, params }) => {
			if (method === "Runtime.exceptionThrown") problems.push(params.exceptionDetails.exception?.description ?? params.exceptionDetails.text);
			if (method === "Runtime.consoleAPICalled" && params.type === "error") problems.push(params.args.map((one) => one.value ?? one.description).join(" "));
		});
		await ask("Page.enable");
		await ask("Runtime.enable");
		const send_key = async (type, [key, code, number], modifiers, text) => {
			// What the browser does with these in a text isn't in the event; a real keyboard's go through its own shortcuts.
			const commands = type === "keyDown" && modifiers === 2 ? { a: ["selectAll"], z: ["undo"], y: ["redo"] }[key] : undefined;
			await ask("Input.dispatchKeyEvent", { type: type === "keyDown" && !text ? "rawKeyDown" : type, key, code, windowsVirtualKeyCode: number, modifiers, text, commands });
		};
		const of = (name) => KEYS[name] ?? [name, /[a-z]/i.test(name) ? `Key${name.toUpperCase()}` : "", name.toUpperCase().charCodeAt(0)];
		const stroke = async (one, modifiers) => {
			const text = modifiers & 3 ? undefined : one[0] === "Enter" ? "\r" : [...one[0]].length === 1 ? one[0] : undefined;
			await send_key("keyDown", one, modifiers, text);
			await send_key("keyUp", one, modifiers);
		};
		return {
			problems,
			open: async (url, width, height) => {
				await ask("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: false });
				await ask("Emulation.setFocusEmulationEnabled", { enabled: true });
				const loaded = new Promise((good) => { const hear = ({ method }) => { if (method === "Page.loadEventFired") { heard.delete(hear); good(); } }; heard.add(hear); });
				await ask("Page.navigate", { url });
				await loaded;
			},
			evaluate: async (expression) => {
				const { result, exceptionDetails } = await ask("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
				if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
				return result.value;
			},
			press: async (combo) => {
				const { name, held } = split(combo);
				let modifiers = 0;
				for (const one of held) { modifiers |= one[4]; await send_key("keyDown", one, modifiers); }
				await stroke(of(modifiers & 8 && name.length === 1 ? name.toUpperCase() : name), modifiers);
				for (const one of held.reverse()) { modifiers &= ~one[4]; await send_key("keyUp", one, modifiers); }
			},
			type: async (text) => { for (const one of text) await stroke(of(one === " " ? "space" : one), 0); },
			click: async (x, y, { button = "left", count = 1, ctrl = false, shift = false } = {}) => {
				const modifiers = (ctrl ? 2 : 0) | (shift ? 8 : 0);
				await ask("Input.dispatchMouseEvent", { type: "mouseMoved", x, y, modifiers });
				for (let i = 1; i <= count; i++) {
					await ask("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button, clickCount: i, modifiers });
					await ask("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button, clickCount: i, modifiers });
				}
			},
			move: (x, y) => ask("Input.dispatchMouseEvent", { type: "mouseMoved", x, y }),
			tap: async (x, y) => {
				await ask("Emulation.setTouchEmulationEnabled", { enabled: true });
				await ask("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x, y }] });
				await ask("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
				await ask("Emulation.setTouchEmulationEnabled", { enabled: false });
			},
			wheel: (x, y, by) => ask("Input.dispatchMouseEvent", { type: "mouseWheel", x, y, deltaX: 0, deltaY: by }),
			close: () => { close(); child.end(); },
		};
	} catch (error) {
		child.end();
		throw error;
	}
}

export async function start(binary, profile) {
	mkdirSync(profile, { recursive: true });
	return /firefox/i.test(binary) ? start_firefox(binary, profile) : start_chromium(binary, profile);
}
