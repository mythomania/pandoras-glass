// A browser without a window that a test tells what a person does: with real keys and presses, not calls of functions. It gets a
// profile of its own in dir, listens on this machine only, and can't reach any other (lua/everything_tests/apart.lua): the machine's settings can have it load
// extensions, which change pages and open tabs in front of ours, and no test needs the network.
//
//   const browser = await launch(kind, binary, dir, text, front); kind: "chromium", by the DevTools protocol, or "firefox", by WebDriver BiDi;
//     text: how large the person wants text, 16 if they didn't say; front: { name, pin }: a name that leads to this machine for this
//     browser only, and which certificate it takes there (front.js)
//   await browser.open(address, width, height), browser.size(width, height); without a size it stays as it was
//   await browser.evaluate(expression) -> its value, or what it promises, as JSON has it
//   await browser.press("ctrl+shift+z"), browser.type("text")
//   await browser.click(x, y, { button, count, ctrl, shift }); button: "left" or "right"
//   await browser.move(x, y), browser.hold(x, y), browser.release(x, y): the left button goes down and stays there until release
//   await browser.tap(x, y, { ms, to, during }), browser.wheel(x, y, pixels down, across, ctrl); ms: for how long the finger stays, 0 if it isn't said; to:
//     [x, y], where it moves to at once; during(): awaited while it is there. Neither browser sends a contextmenu for that.
//   await browser.pinch(x, y, from, to): two fingers beside each other, that far apart, with x and y in the middle
//   browser.problems: errors of the page, and what it wrote as such; to be emptied by who reads them
//   await browser.so(words): what the person or the device is like: dark, still, no_hover; only in Chromium
//   await browser.picture() -> a PNG in base64; browser.said(asked) -> what a screen reader is told, see below
//   await browser.end(): also of whatever else it has started
// The browser ends with this process as well, also if that is killed, and then its profile is deleted. That needs bubblewrap.
//
// It starts nothing outside of lua/everything_tests/apart.lua: Chromium writes to the folders of whoever runs it even with a profile of its own.
import { spawn } from "node:child_process";
import fs from "node:fs";

if (!process.env.TESTS_APART) throw new Error("lua/everything_tests/apart.lua has to run this, so that no browser reaches the folders and the screen of whoever does");
if (!process.env.TESTS_OWN_NETWORK) throw new Error("no browser is started that could reach the network: lua/everything_tests/apart.lua needs unshare, setpriv and ip, and user namespaces");

/**
 * How long a test waits for something that has to come (ms). Only what never comes takes so long. A computer that is busy with
 * other things can need many times as long as usual, which is no fault of what is tested, and how long a whole test takes
 * doesn't say either whether something is stuck.
 */
export const PATIENCE = 120000;

const env = { ...process.env };
// Set for other programs; a browser with libraries of its own can only load them wrongly.
delete env.LD_LIBRARY_PATH;
delete env.LD_PRELOAD;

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
	// "+" itself, too.
	const names = combo.split(/\+(?=.)/), name = names.pop();
	return { name, held: names.map((one) => HELD[one]) };
}

/** A connection that numbers what it asks. */
async function connect(address) {
	const socket = new WebSocket(address), waiting = new Map(), heard = new Set();
	await new Promise((good, bad) => { socket.onopen = good; socket.onerror = () => bad(new Error("no connection to " + address)); });
	let last = 0;
	socket.onmessage = ({ data }) => {
		const said = JSON.parse(data), wait = waiting.get(said.id);
		if (!wait) return heard.forEach((hear) => hear(said));
		waiting.delete(said.id);
		clearTimeout(wait.late);
		if (said.error) wait.bad(new Error(`${wait.method}: ${JSON.stringify(said.error)} ${said.message ?? ""}`));
		else wait.good(said.result);
	};
	const ask = (method, params = {}, more = {}) => new Promise((good, bad) => {
		const late = setTimeout(() => bad(new Error(`${method}: no answer for ${PATIENCE / 1000} s`)), PATIENCE);
		late.unref();
		waiting.set(++last, { good, bad, method, late });
		socket.send(JSON.stringify({ id: last, method, params, ...more }));
	});
	return { ask, heard };
}

async function chromium(start, dir, text, front, bars) {
	const profile = `${dir}/profile-chromium`;
	// If Chromium can't make it, it takes the profile of whoever runs the tests, without a word.
	fs.mkdirSync(profile, { recursive: true });
	fs.accessSync(profile, fs.constants.W_OK | fs.constants.X_OK);
	const { ask: ask_all, heard } = await connect(await start(["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${profile}`, "--no-first-run",
		`--blink-settings=defaultFontSize=${text}`, "--no-default-browser-check", "--disable-gpu", ...bars ? [] : ["--hide-scrollbars"], "--force-device-scale-factor=1",
		"--font-render-hinting=none", "--disable-background-networking", "--disable-component-update",
		// Port 9 discards what it gets, if there is anything. A browser doesn't use it for the addresses of this machine.
		"--proxy-server=127.0.0.1:9", ...front ? ["--proxy-bypass-list=" + front.name, `--host-resolver-rules=MAP ${front.name} 127.0.0.1`,
			"--ignore-certificate-errors-spki-list=" + front.pin] : [], "about:blank"], /DevTools listening on (ws:\/\/\S+)/));
	const { targetId } = await ask_all("Target.createTarget", { url: "about:blank" });
	const { sessionId } = await ask_all("Target.attachToTarget", { targetId, flatten: true });
	const ask = (method, params) => ask_all(method, params, { sessionId });
	const problems = [];
	let loaded, touch = false, w = 800, h = 600;
	heard.add(({ method, params }) => {
		if (method === "Page.loadEventFired") loaded?.();
		if (method === "Runtime.exceptionThrown") problems.push(params.exceptionDetails.exception?.description ?? params.exceptionDetails.text);
		if (method === "Runtime.consoleAPICalled" && params.type === "error") problems.push(params.args.map((one) => one.value ?? one.description).join(" "));
	});
	await ask("Page.enable");
	await ask("Runtime.enable");
	await ask("Emulation.setFocusEmulationEnabled", { enabled: true });
	const size = (width = w, height = h) => {
		[w, h] = [width, height];
		return ask("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: touch });
	};
	const mouse = (type, x, y, more) => ask("Input.dispatchMouseEvent", { type, x, y, ...more });
	const send_key = (type, [key, code, number], modifiers, text) => {
		// What the browser does with these in a text isn't in the event; a real keyboard's go through its own shortcuts.
		const commands = type === "keyDown" && modifiers === 2 ? { a: ["selectAll"], z: ["undo"], y: ["redo"] }[key] : undefined;
		return ask("Input.dispatchKeyEvent", { type: type === "keyDown" && !text ? "rawKeyDown" : type, key, code, windowsVirtualKeyCode: number, modifiers, text, commands });
	};
	const of = (name) => KEYS[name] ?? [name, /[a-z]/i.test(name) ? `Key${name.toUpperCase()}` : "", name.toUpperCase().charCodeAt(0)];
	const stroke = async (one, modifiers) => {
		await send_key("keyDown", one, modifiers, modifiers & 3 ? undefined : one[0] === "Enter" ? "\r" : [...one[0]].length === 1 ? one[0] : undefined);
		await send_key("keyUp", one, modifiers);
	};
	return {
		problems, size,
		async open(address, width, height) {
			await size(width, height);
			const done = new Promise((good) => { loaded = good; });
			await ask("Page.navigate", { url: address });
			await done;
		},
		async evaluate(expression) {
			const { result, exceptionDetails } = await ask("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
			if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
			return result.value;
		},
		async press(combo) {
			const { name, held } = split(combo);
			let modifiers = 0;
			for (const one of held) { modifiers |= one[4]; await send_key("keyDown", one, modifiers); }
			await stroke(of(modifiers & 8 && name.length === 1 ? name.toUpperCase() : name), modifiers);
			for (const one of held.reverse()) { modifiers &= ~one[4]; await send_key("keyUp", one, modifiers); }
		},
		async type(text) { for (const one of text) await stroke(of(one === " " ? "space" : one), 0); },
		async click(x, y, { button = "left", count = 1, ctrl = false, shift = false } = {}) {
			const modifiers = (ctrl ? 2 : 0) | (shift ? 8 : 0);
			await mouse("mouseMoved", x, y, { modifiers });
			for (let clickCount = 1; clickCount <= count; clickCount++) {
				await mouse("mousePressed", x, y, { button, clickCount, modifiers });
				await mouse("mouseReleased", x, y, { button, clickCount, modifiers });
			}
		},
		move: (x, y) => mouse("mouseMoved", x, y),
		async hold(x, y) {
			await mouse("mouseMoved", x, y);
			await mouse("mousePressed", x, y, { button: "left", buttons: 1, clickCount: 1 });
		},
		release: (x, y) => mouse("mouseReleased", x, y, { button: "left", clickCount: 1 }),
		async tap(x, y, { ms = 0, to, during } = {}) {
			await ask("Emulation.setTouchEmulationEnabled", { enabled: true });
			await ask("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x, y }] });
			if (to) await ask("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x: to[0], y: to[1] }] });
			await new Promise((good) => setTimeout(good, ms));
			await during?.();
			await ask("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
			await ask("Emulation.setTouchEmulationEnabled", { enabled: touch });
		},
		async pinch(x, y, from, to) {
			const fingers = (apart) => [{ x: x - apart / 2, y, id: 0 }, { x: x + apart / 2, y, id: 1 }];
			await ask("Emulation.setTouchEmulationEnabled", { enabled: true, maxTouchPoints: 2 });
			await ask("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: fingers(from) });
			for (let i = 1; i <= 4; i++) await ask("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: fingers(from + (to - from) * i / 4) });
			await ask("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
			await ask("Emulation.setTouchEmulationEnabled", { enabled: touch });
		},
		wheel: (x, y, by, across = 0, ctrl = false) => mouse("mouseWheel", x, y, { deltaX: across, deltaY: by, modifiers: ctrl ? 2 : 0 }),
		async so(words) {
			await ask("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: words.includes("dark") ? "dark" : "light" },
				{ name: "prefers-reduced-motion", value: words.includes("still") ? "reduce" : "no-preference" }] });
			touch = words.includes("no_hover");
			await ask("Emulation.setTouchEmulationEnabled", { enabled: touch });
			await size();
		},
		picture: async () => (await ask("Page.captureScreenshot", { format: "png" })).data,
		// All that there is for a screen reader, in order, as page_test writes what a window says.
		async said() {
			const { nodes } = await ask("Accessibility.getFullAXTree"), by = new Map(nodes.map((n) => [n.nodeId, n])), out = [];
			const go = (n) => {
				const so = Object.fromEntries((n.properties ?? []).map((p) => [p.name, p.value.value]));
				if (!n.ignored) out.push([n.role.value, n.name?.value ?? "", n.value?.value ?? "", so.checked ?? "", so.expanded ?? "", so.selected ? "selected" : "",
					so.disabled ? "disabled" : "", so.focused ? "focused" : ""].map((s) => String(s).replace(/\s+/g, " ")).join("\t"));
				for (const id of n.childIds) go(by.get(id));
			};
			go(nodes[0]);
			return out;
		},
		close: () => ask_all("Browser.close"),
	};
}

// What page_test calls the same.
const ALSO = { textbox: ["textbox", "searchbox"], img: ["image"] };

async function firefox(start, dir, text, front, bars) {
	const profile = `${dir}/profile-firefox`;
	fs.mkdirSync(profile, { recursive: true });
	const settings = { "browser.shell.checkDefaultBrowser": false, "browser.startup.homepage_override.mstone": "ignore",
		"datareporting.policy.dataSubmissionEnabled": false, "toolkit.telemetry.reportingpolicy.firstRun": false, "app.update.enabled": false,
		"network.proxy.type": 1, "network.proxy.http": "127.0.0.1", "network.proxy.http_port": 9, "network.proxy.ssl": "127.0.0.1",
		"network.proxy.ssl_port": 9,
		// Bars that take up no room, as in Chromium, where there is none.
		"widget.gtk.overlay-scrollbars.enabled": !bars, "ui.useOverlayScrollbars": bars ? 0 : 1, "widget.non-native-theme.scrollbar.size.override": bars,
		"font.size.variable.x-western": text, "layout.css.devPixelsPerPx": "1.0", "layout.css.prefers-color-scheme.content-override": 1,
		"ui.systemUsesDarkTheme": 0, "browser.theme.content-theme": 1, "browser.theme.toolbar-theme": 1,
		...front ? { "network.proxy.no_proxies_on": front.name, "network.dns.localDomains": front.name } : {} };
	fs.writeFileSync(profile + "/user.js", Object.entries(settings).map(([k, v]) => `user_pref(${JSON.stringify(k)}, ${JSON.stringify(v)});`).join("\n"));
	const address = await start(["--headless", "--no-remote", "--profile", profile, "--remote-debugging-port=0"], /WebDriver BiDi listening on (ws:\/\/\S+)/);
	const { ask, heard } = await connect(address + "/session");
	await ask("session.new", { capabilities: front ? { alwaysMatch: { acceptInsecureCerts: true } } : {} });
	await ask("session.subscribe", { events: ["log.entryAdded"] });
	// The window that it begins with doesn't always count as the active one, and then a page isn't told of the focus.
	const { context } = await ask("browsingContext.create", { type: "window" });
	await ask("browsingContext.activate", { context });
	const problems = [];
	heard.add(({ method, params }) => { if (method === "log.entryAdded" && params.level === "error") problems.push(params.text); });
	const act = (actions) => ask("input.performActions", { context, actions });
	const key = (type, value) => ({ type, value }), pause = { type: "pause" };
	const to = (x, y) => ({ type: "pointerMove", x: Math.round(x), y: Math.round(y) });
	const mouse = (actions) => ({ type: "pointer", id: "mouse", parameters: { pointerType: "mouse" }, actions });
	const size = (width, height) => ask("browsingContext.setViewport", { context, viewport: { width, height } });
	return {
		problems, size,
		async open(url, width, height) {
			if (width) await size(width, height);
			await ask("browsingContext.navigate", { context, url, wait: "complete" });
		},
		async evaluate(expression) {
			const { result, exceptionDetails } = await ask("script.evaluate", { expression: `(async () => JSON.stringify(await (${expression})))()`, target: { context }, awaitPromise: true });
			if (exceptionDetails) throw new Error(exceptionDetails.text);
			return result.value === undefined ? undefined : JSON.parse(result.value);
		},
		press(combo) {
			const { name, held } = split(combo), value = KEYS[name]?.[3] ?? name;
			return act([{ type: "key", id: "keys", actions: [...held.map((one) => key("keyDown", one[3])), key("keyDown", value), key("keyUp", value),
				...held.reverse().map((one) => key("keyUp", one[3]))] }]);
		},
		type: (text) => act([{ type: "key", id: "keys", actions: [...text].flatMap((one) => [key("keyDown", one), key("keyUp", one)]) }]),
		click(x, y, { button = "left", count = 1, ctrl = false, shift = false } = {}) {
			const held = [...ctrl ? [HELD.ctrl] : [], ...shift ? [HELD.shift] : []], number = button === "left" ? 0 : 2;
			const presses = Array.from({ length: count }, () => [{ type: "pointerDown", button: number }, { type: "pointerUp", button: number }]).flat();
			return act([{ type: "key", id: "keys", actions: [...held.map((one) => key("keyDown", one[3])), pause, ...presses.map(() => pause), ...held.map((one) => key("keyUp", one[3]))] },
				mouse([...held.map(() => pause), to(x, y), ...presses])]);
		},
		move: (x, y) => act([mouse([to(x, y)])]),
		hold: (x, y) => act([mouse([to(x, y), { type: "pointerDown", button: 0 }])]),
		release: () => ask("input.releaseActions", { context }),
		async tap(x, y, { ms = 0, to: there, during } = {}) {
			const finger = (actions) => act([{ type: "pointer", id: "finger", parameters: { pointerType: "touch" }, actions }]);
			const up = { type: "pointerUp", button: 0 };
			if (!ms && !there && !during) return finger([to(x, y), { type: "pointerDown", button: 0 }, up]);
			await finger([to(x, y), { type: "pointerDown", button: 0 }, ...there ? [to(...there)] : [], { type: "pause", duration: ms }]);
			await during?.();
			await finger([up]);
		},
		pinch: (x, y, from, end) => act([-1, 1].map((side) => ({ type: "pointer", id: `finger ${side}`, parameters: { pointerType: "touch" }, actions: [
			to(x + side * from / 2, y), { type: "pointerDown", button: 0 }, ...[1, 2, 3, 4].map((i) => to(x + side * (from + (end - from) * i / 4) / 2, y)),
			{ type: "pointerUp", button: 0 }] }))),
		wheel: (x, y, by, across = 0, ctrl = false) => act([{ type: "key", id: "keys", actions: ctrl ? [key("keyDown", HELD.ctrl[3]), pause, key("keyUp", HELD.ctrl[3])] : [] },
			{ type: "wheel", id: "wheel", actions: [...ctrl ? [pause] : [], { type: "scroll", x: Math.round(x), y: Math.round(y), deltaX: across, deltaY: by }] }]),
		async so(words) { if (words.length) throw new Error("Firefox can't be told what the person wants"); },
		picture: async () => (await ask("browsingContext.captureScreenshot", { context })).data,
		// It only answers how many there are with a role and a name, or with a role.
		async said(asked) {
			const out = [], count = async (value) => (await ask("browsingContext.locateNodes", { context, locator: { type: "accessibility", value } })).nodes.length;
			for (const one of new Set(asked.flatMap((line) => { const [role, name = ""] = line.split("\t"); return [role + "\t" + name, role + "\t"]; }))) {
				const [role, name] = one.split("\t");
				let n = 0;
				for (const r of ALSO[role] ?? [role]) n += await count(name ? { role: r, name } : { role: r });
				// It has no role to ask for what unfolds something.
				if (role === "button") n += await this.evaluate(`[...(document.querySelector(":modal") ?? document).querySelectorAll("summary")].filter((el) => ${JSON.stringify(name)} === "" || el.textContent.trim() === ${JSON.stringify(name)}).length`);
				// Nor does it say in Chromium's way that this is one.
				if (role === "group" && !name) n -= await this.evaluate(`[...(document.querySelector(":modal") ?? document).querySelectorAll("details")].filter((el) => el.checkVisibility()).length`);
				out.push(one + "\t" + n);
			}
			return out;
		},
		close: () => ask("browser.close"),
	};
}

// bars: how wide scroll bars are, which take up room then, as on many desktops; the page has to tell Chromium the same with ::-webkit-scrollbar.
// $1: the profile; then the browser with its arguments. The standard input ends with whoever started this, however that ends. In a PID namespace, all
// processes of the browser end with the first one. What they still write at their end can hinder the first rm.
const RUN = `exec 3<&0
profile=$1; shift
bwrap --die-with-parent --unshare-pid --dev-bind / / --proc /proc -- "$@" < /dev/null 3<&- & browser=$!
trap "" TERM INT HUP
(read _ <&3; kill -9 $browser) & watcher=$!
wait $browser; code=$?
kill -9 $watcher
rm -rf "$profile" 2> /dev/null || rm -rf "$profile"
exit $code`;

export async function launch(kind, binary, dir, text = 16, front, bars = 0) {
	let child;
	const kill = () => child?.stdin.destroy();
	// Who ends a test that takes too long only ends us.
	for (const signal of ["SIGTERM", "SIGINT"]) process.on(signal, () => { kill(); process.exit(1); });
	const start = (args, ready) => new Promise((good, bad) => {
		child = spawn("sh", ["-c", RUN, "sh", `${dir}/profile-${kind}`, binary, ...args], { stdio: ["pipe", "ignore", "pipe"], env, detached: true });
		let said = "";
		const late = setTimeout(() => bad(new Error(`${kind} doesn't start: ${said.slice(-2000)}`)), PATIENCE);
		late.unref();
		child.stderr.on("data", (bytes) => {
			said += bytes;
			const found = ready.exec(said);
			if (!found) return;
			clearTimeout(late);
			good(found[1]);
		});
		child.on("error", bad);
		child.on("exit", (code) => bad(new Error(`${kind} ended with ${code}: ${said.slice(-2000)}`)));
	});
	try {
		const browser = await (kind === "firefox" ? firefox : chromium)(start, dir, text, front, bars);
		browser.end = async () => {
			const ended = new Promise((good) => child.once("exit", good));
			browser.close().catch(() => {});
			if (child.exitCode === null && child.signalCode === null) await Promise.race([ended, new Promise((good) => setTimeout(good, 5000))]);
			kill();
		};
		return browser;
	} catch (error) {
		kill();
		throw error;
	}
}
