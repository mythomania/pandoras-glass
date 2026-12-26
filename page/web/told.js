// What the computer says by itself: what is followed, how far something is, and that a late answer is there. The other side is lua/web/telling.lua, which has the messages.
// The WebSocket is only open while somebody listens. If it breaks, it's opened again, and everything followed from then on may have missed something.
import * as json from "./json.js";
/** @import { HeardFollowed } from "./carried.js" */
/** @import { Progress, Running } from "../results.js" */

/** @typedef {{ at: string, name: string, hear: (heard: HeardFollowed) => void, has_started: boolean, is_interrupted: boolean }} Followed */
/** @typedef {{ ready: () => void, progress: (progress: Progress) => void }} Waiting */

const NO_CONNECTION = "The computer can't be reached.";
/** The computer says something at least every 25 s. Without anybody who listens, it's closed after a while. */
const SILENT_MS = 60000, UNUSED_MS = 10000;
const SOONEST_MS = 1000, LATEST_MS = 30000;
const NOT_LET_IN = 4001;

/** @type {Map<number, Followed>} */
const followed = new Map();
/** @type {Map<string, Set<Waiting>>} */
const waiting = new Map();
/** @type {WebSocket | null} */
let socket = null;
let last_id = 0, wait_ms = SOONEST_MS, broken_since = 0;
/** @type {ReturnType<typeof setTimeout> | undefined} */
let silent;
/** @type {ReturnType<typeof setTimeout> | undefined} */
let unused;
/** @type {ReturnType<typeof setTimeout> | undefined} */
let again;

const is_needed = () => followed.size > 0 || waiting.size > 0;

/** @param {{ is: string, id?: number, at?: string, name?: string, call?: string }} message */
function say(message) {
	if (socket?.readyState === WebSocket.OPEN) socket.send(JSON.stringify(message));
}

/** Whoever waits looks for itself. */
function ready_all() {
	for (const all of [...waiting.values()]) for (const one of [...all]) one.ready();
}

/** @param {string} why */
function interrupt(why) {
	for (const one of [...followed.values()]) {
		if (one.is_interrupted) continue;
		one.is_interrupted = true;
		one.hear({ is: "interrupted", why });
	}
}

/** @param {unknown} data */
function deal(data) {
	/** @type {unknown} */
	const said = JSON.parse(String(data));
	if (typeof said !== "object" || said === null || !("is" in said)) return;
	if (said.is === "here") return say({ is: "here" });
	if ("call" in said && typeof said.call === "string") {
		const all = [...waiting.get(said.call) ?? []];
		if (said.is === "ready") for (const one of all) one.ready();
		else if (said.is === "progress" && "done" in said && typeof said.done === "number" && "unit" in said) {
			const { unit } = said, total = "total" in said && typeof said.total === "number" ? said.total : undefined;
			if (unit === "bytes" || unit === "files" || unit === "pages" || unit === "versions") for (const one of all) one.progress({ done: said.done, total, unit });
		}
		return;
	}
	const one = "id" in said && typeof said.id === "number" ? followed.get(said.id) : undefined;
	if (!one) return;
	if (said.is === "started") {
		// What was said while nobody was connected, the computer doesn't know of.
		const can_have_missed_some = one.has_started || "can_have_missed_some" in said && said.can_have_missed_some === true;
		one.has_started = true;
		one.is_interrupted = false;
		one.hear({ is: "started", can_have_missed_some });
	} else if (said.is === "heard" && "value" in said) one.hear({ is: "heard", value: json.of(said.value) });
	else if (said.is === "interrupted" && "why" in said && typeof said.why === "string") {
		one.is_interrupted = true;
		one.hear({ is: "interrupted", why: said.why });
	}
}

/** @param {string} why */
function broke(why) {
	clearTimeout(silent);
	socket = null;
	broken_since ||= Date.now();
	interrupt(why);
	if (Date.now() - broken_since > SILENT_MS) ready_all();
	if (!is_needed()) return;
	again = setTimeout(open, wait_ms * (0.5 + Math.random() / 2));
	wait_ms = Math.min(2 * wait_ms, LATEST_MS);
}

function open() {
	clearTimeout(again);
	if (socket || !is_needed()) return;
	const address = new URL("told", location.href);
	address.protocol = address.protocol === "https:" ? "wss:" : "ws:";
	const own = socket = new WebSocket(address);
	const listen = () => {
		clearTimeout(silent);
		silent = setTimeout(() => {
			own.close();
			if (socket === own) broke(NO_CONNECTION);
		}, SILENT_MS);
	};
	listen();
	own.addEventListener("open", () => {
		if (socket !== own) return own.close();
		wait_ms = SOONEST_MS;
		broken_since = 0;
		for (const [id, { at, name }] of followed) say({ is: "follow", id, at, name });
		for (const call of waiting.keys()) say({ is: "wait", call });
	});
	own.addEventListener("message", ({ data }) => {
		if (socket !== own) return;
		listen();
		deal(data);
	});
	own.addEventListener("close", ({ code }) => {
		if (socket === own) broke(code === NOT_LET_IN ? "This device isn't connected any more. Open a new link from the computer." : NO_CONNECTION);
	});
}

function look() {
	clearTimeout(unused);
	if (is_needed()) return open();
	unused = setTimeout(() => {
		const own = socket;
		socket = null;
		clearTimeout(silent);
		own?.close();
	}, UNUSED_MS);
}

/** Without waiting for the next time, if it's broken. */
function hurry() {
	if (document.visibilityState !== "visible" || socket) return;
	wait_ms = SOONEST_MS;
	open();
}
addEventListener("online", hurry);
document.addEventListener("visibilitychange", hurry);

/**
 * @param {string} at
 * @param {string} name
 * @param {(heard: HeardFollowed) => void} hear
 * @returns {Running}
 */
export function follow(at, name, hear) {
	const id = ++last_id;
	followed.set(id, { at, name, hear, has_started: false, is_interrupted: false });
	say({ is: "follow", id, at, name });
	look();
	return {
		stop() {
			if (!followed.delete(id)) return;
			say({ is: "leave", id });
			look();
		},
		follow_progress: undefined,
	};
}

/**
 * Until it's worth asking for a call again.
 * @param {string} call
 * @param {(progress: Progress) => void} progress
 * @param {AbortSignal} [signal]
 * @returns {Promise<void>}
 */
export function wait_for(call, progress, signal) {
	return new Promise((resolve) => {
		const all = waiting.get(call) ?? new Set();
		const ready = () => {
			all.delete(one);
			if (!all.size) waiting.delete(call);
			look();
			resolve();
		};
		/** @type {Waiting} */
		const one = { ready, progress };
		if (!all.size) say({ is: "wait", call });
		waiting.set(call, all.add(one));
		signal?.addEventListener("abort", ready, { once: true });
		look();
	});
}
