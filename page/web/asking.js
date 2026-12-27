// The page's side of lua/web/reaching.lua: what a function of a thing far away does is a request, and the browser keeps what may be kept.
//
//   side(): a Side of web.carried, for the addresses beside the page
//   ask_there(asked, hear): that of the Side. name: "": the thing itself, with its type
//   begin(name, kind, told): what the device begins at, such as "home". kind: from its interface, such as folder_carried.Folder(side)
import { ask } from "./carried.js";
import * as json from "./json.js";
import { bytes_of, text_of } from "./bytes.js";
import { is_old_wanted } from "./kept.js";
import { follow, wait_for } from "./told.js";
/** @import { Asked, Carried, Side } from "./carried.js" */
/** type: of a thing that was asked for by its address. @typedef {import("./carried.js").Heard & { type?: string | undefined }} Heard */
/** @import { Progress, Result, Running } from "../results.js" */

const NO_CONNECTION = "The computer can't be reached.", AGAIN_MS = 1000;
/** What a server takes at most is 16 KB, with the headers. */
const MOST = 8000;
/** What it takes at once with a change (bytes). */
const MOST_SENT = 32 * 1024 * 1024;
/** This computer, or a tunnel to another: reached without any network, too. */
const IS_HERE = ["localhost", "127.0.0.1"].includes(location.hostname);
/** For so long it's asked how a change ended, when nobody answers, and by so much both clocks can differ. */
const LONGEST_MS = 60000, CLOCKS_MS = 5000;

/** @param {number} ms */
const after = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/** What says that an answer comes later doesn't keep its connection (RFC 7240). */
const LATER = { Prefer: "respond-async" };

/** Something is under way, by this key. */
class Later {
	/** @param {string} call */
	constructor(call) {
		this.call = call;
	}
}

/** @returns {never} */
function only_there() {
	throw new Error("only the computer gives things out");
}

/**
 * @param {unknown} answer
 * @returns {Heard}
 */
function heard_of(answer) {
	if (typeof answer === "object" && answer !== null && "is" in answer) {
		const why = "why" in answer && typeof answer.why === "string" ? answer.why : "";
		switch (answer.is) {
			case "done": return { is: "done", value: "value" in answer ? json.of(answer.value) : undefined, type: "type" in answer && typeof answer.type === "string" ? answer.type : undefined };
			case "failed": case "unclear": return { is: answer.is, why };
			case "stopped": return { is: "stopped" };
			case "not now": return { is: "not now", why, again_in_ms: "again_in_ms" in answer && typeof answer.again_in_ms === "number" ? answer.again_in_ms : undefined };
		}
	}
	return { is: "failed", why: "The computer answered with something that this page doesn't know." };
}

/** What becomes of an answer that is bytes, and no JSON. @typedef {(buffer: ArrayBuffer) => string} Content */
/** @type {Content} */
const as_text = (buffer) => text_of(new Uint8Array(buffer));

/**
 * @param {Response} answer
 * @param {Content} content
 * @returns {Promise<Heard | Later>}
 */
async function heard_in(answer, content) {
	const type = answer.headers.get("Content-Type");
	if (answer.status === 202) {
		/** @type {unknown} */
		const said = await answer.json();
		if (typeof said === "object" && said !== null && "call" in said && typeof said.call === "string") return new Later(said.call);
	}
	if (type === "application/json") return heard_of(await answer.json());
	if (type === "application/octet-stream") return { is: "done", value: content(await answer.arrayBuffer()) };
	if (answer.status === 403) return { is: "failed", why: "This device isn't connected any more. Open a new link from the computer." };
	return { is: "not now", why: NO_CONNECTION, again_in_ms: undefined };
}

/** Names one change, for the computer to know it by when it comes again. */
const new_key = () => Array.from(crypto.getRandomValues(new Uint8Array(16)), (byte) => byte.toString(16).padStart(2, "0")).join("");

/**
 * What became of a change whose answer didn't come, or comes later.
 * @param {string} key
 * @param {(progress: Progress) => void} progress
 * @param {number} sent when (Date.now)
 * @param {Content} content
 * @returns {Promise<Heard>}
 */
async function ending_of(key, progress, sent, content) {
	let until = performance.now() + LONGEST_MS;
	for (let wait = AGAIN_MS; performance.now() < until; wait = Math.min(2 * wait, 10 * AGAIN_MS)) {
		try {
			const answer = await fetch(`calls/${key}`, { headers: LATER });
			if (answer.status !== 404) {
				const heard = await heard_in(answer, content);
				if (!(heard instanceof Later)) return heard;
				await wait_for(key, progress);
				until = performance.now() + LONGEST_MS;
				continue;
			}
			/** @type {unknown} */
			const said = await answer.json();
			const knows_ms = typeof said === "object" && said !== null && "knows_ms" in said && typeof said.knows_ms === "number" ? said.knows_ms : 0;
			if (Date.now() - sent + CLOCKS_MS < knows_ms) return { is: "not now", why: "It didn't reach the computer.", again_in_ms: undefined };
			break;
		} catch {
			await after(wait);
		}
	}
	return { is: "unclear", why: "The connection broke, so it isn't known whether this was done." };
}

/**
 * @param {string} address
 * @param {string | undefined} given
 * @param {string} key
 * @param {(progress: Progress) => void} progress
 * @param {Content} content
 * @returns {Promise<Heard>}
 */
async function change(address, given, key, progress, content) {
	/** @type {unknown} */
	const value = given === undefined ? undefined : JSON.parse(given);
	// A text that is all of it goes as its bytes, like one that comes.
	const body = typeof value === "string" ? bytes_of(value) : given ?? "";
	if (body.length > MOST_SENT) return { is: "failed", why: "This is too much to be sent at once." };
	if (!navigator.onLine && !IS_HERE) return { is: "not now", why: NO_CONNECTION, again_in_ms: undefined };
	const sent = Date.now();
	try {
		const heard = await heard_in(await fetch(address, { method: "POST", body,
			headers: { ...LATER, "Idempotency-Key": key, "Content-Type": typeof value === "string" ? "application/octet-stream" : "application/json" } }), content);
		if (!(heard instanceof Later)) return heard;
		await wait_for(key, progress);
	} catch {}
	return ending_of(key, progress, sent, content);
}

/** What this function gives, for whoever fetches it without this page. @param {string} at @param {string} name */
export const address_there = (at, name) => `to/${encodeURIComponent(at)}${name && `/${name}`}`;

/**
 * @param {Asked} asked
 * @param {(heard: Heard) => void} hear
 * @param {Content} [content]
 * @returns {Running}
 */
export function ask_there({ at, name, does, given, version }, hear, content = as_text) {
	const thing = address_there(at, name);
	/** @type {((progress: Progress) => void)[]} */
	const hearing = [];
	/** @param {Progress} progress */
	const tell_progress = (progress) => hearing.forEach((one) => one(progress));
	/** @param {(progress: Progress) => void} one */
	const follow_progress = (one) => void hearing.push(one);
	/** @param {string} key */
	const stop = (key) => void fetch(`calls/${key}/stop`, { method: "POST" }).catch(() => {});
	if (does !== "reads") {
		const key = new_key();
		change(thing, given, key, tell_progress, content).then(hear).catch(reportError);
		// Hanging up doesn't mean it, as a phone does that when it loses its network.
		return { stop: () => stop(key), follow_progress };
	}
	const is_old = is_old_wanted(), aborting = new AbortController(), { signal } = aborting;
	const query = [version && `as=${version}`, given === undefined ? "" : `with=${encodeURIComponent(given)}`].filter(Boolean).join("&");
	const address = thing + (query && `?${query}`);
	const run = async () => {
		if (address.length > MOST) return hear(await change(thing, given, new_key(), tell_progress, content));
		/** @type {Heard} */
		let heard = { is: "not now", why: NO_CONNECTION, again_in_ms: undefined };
		if (is_old) {
			const old = await fetch(address, { cache: "only-if-cached", mode: "same-origin", signal }).then((answer) => heard_in(answer, content)).catch(() => null);
			return hear(old && !(old instanceof Later) ? old : heard);
		}
		// Reading can be asked for again. Whether the browser has to ask at all if it has it is in the answer's Cache-Control.
		for (let i = 0; i < 2; i++) {
			try {
				const got = await heard_in(await fetch(address, { signal, headers: LATER }), content);
				if (!(got instanceof Later)) {
					heard = got;
					break;
				}
				const leave = () => stop(got.call);
				signal.addEventListener("abort", leave, { once: true });
				await wait_for(got.call, tell_progress, signal);
				signal.removeEventListener("abort", leave);
				// The same question has its answer now.
				i--;
			} catch {
				if (signal.aborted) return hear({ is: "stopped" });
				if (!i) await after(AGAIN_MS);
			}
		}
		hear(signal.aborted ? { is: "stopped" } : heard);
	};
	// An error of who hears it isn't one of the connection.
	run().catch(reportError);
	return { stop: () => aborting.abort(), follow_progress };
}

/** @returns {Side} */
export function side() {
	return { add: only_there, find: () => undefined, step: () => "", ask: ask_there, follow };
}

/**
 * For contents that are large and no texts, such as geometry: a Side whose answers of bytes stay as they came. Where the interface says that a function gives a content, a name comes instead, and
 * take(name) gives its ArrayBuffer, only while it's being told. What is JSON comes as always.
 * @returns {{ side: Side, take: (name: string) => ArrayBuffer | undefined }}
 */
export function buffers() {
	/** @type {Map<string, ArrayBuffer>} */
	const all = new Map();
	let count = 0;
	/** @type {Content} */
	function keep(buffer) {
		const name = `content ${++count}`;
		all.set(name, buffer);
		return name;
	}
	return { side: { ...side(), ask: (asked, hear) => ask_there(asked, (heard) => {
		try {
			hear(heard);
		} finally {
			if (heard.is === "done" && typeof heard.value === "string") all.delete(heard.value);
		}
	}, keep) }, take: (name) => all.get(name) };
}

/**
 * @template T
 * @param {string} name
 * @param {Carried<T>} kind
 * @param {(result: Result<T>) => void} told
 */
export function begin(name, kind, told) {
	return ask(side(), name, "", "reads", undefined, kind, told);
}
