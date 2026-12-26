// The page's side of lua/web/reaching.lua: what a function of a thing far away does is a request, and the browser keeps what may be kept.
//
//   side(): a Side of web.carried, for the addresses beside the page
//   begin(name, kind, told): what the device begins at, such as "home". kind: from its interface, such as folder_carried.Folder(side)
import { ask } from "./carried.js";
import { bytes_of, text_of } from "./bytes.js";
import { is_old_wanted } from "./kept.js";
/** @import { Asked, Carried, Heard, Side } from "./carried.js" */
/** @import { Result, Running } from "../results.js" */

const NO_CONNECTION = "The computer can't be reached.", AGAIN_MS = 1000;
/** What a server takes at most is 16 KB, with the headers. */
const MOST = 8000;
/** What it takes at once with a change (bytes). */
const MOST_SENT = 32 * 1024 * 1024;
/** For so long it's asked how a change ended, when nobody answers, and by so much both clocks can differ. */
const LONGEST_MS = 60000, CLOCKS_MS = 5000;

/** @param {number} ms */
const after = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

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
			case "done": return { is: "done", value: "value" in answer ? answer.value : undefined };
			case "failed": case "unclear": return { is: answer.is, why };
			case "stopped": return { is: "stopped" };
			case "not now": return { is: "not now", why, again_in_ms: "again_in_ms" in answer && typeof answer.again_in_ms === "number" ? answer.again_in_ms : undefined };
		}
	}
	return { is: "failed", why: "The computer answered with something that this page doesn't know." };
}

/**
 * @param {string} address
 * @param {RequestInit} how
 */
const get = async (address, how) => heard_in(await fetch(address, how));

/**
 * @param {Response} answer
 * @returns {Promise<Heard>}
 */
async function heard_in(answer) {
	const type = answer.headers.get("Content-Type");
	if (type === "application/json") return heard_of(await answer.json());
	if (type === "application/octet-stream") return { is: "done", value: text_of(await answer.bytes()) };
	if (answer.status === 403) return { is: "failed", why: "This device isn't connected any more. Open a new link from the computer." };
	return { is: "not now", why: NO_CONNECTION, again_in_ms: undefined };
}

/** Names one change, for the computer to know it by when it comes again. */
const new_key = () => Array.from(crypto.getRandomValues(new Uint8Array(16)), (byte) => byte.toString(16).padStart(2, "0")).join("");

/**
 * What became of a change whose answer didn't come.
 * @param {string} key
 * @param {number} sent when (Date.now)
 * @returns {Promise<Heard>}
 */
async function ending_of(key, sent) {
	const until = performance.now() + LONGEST_MS;
	for (let wait = AGAIN_MS; performance.now() < until; wait = Math.min(2 * wait, 10 * AGAIN_MS)) {
		try {
			const answer = await fetch(`calls/${key}`);
			if (answer.status !== 404) return await heard_in(answer);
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
 * @returns {Promise<Heard>}
 */
async function change(address, given, key) {
	/** @type {unknown} */
	const value = given === undefined ? undefined : JSON.parse(given);
	// A text that is all of it goes as its bytes, like one that comes.
	const body = typeof value === "string" ? bytes_of(value) : given ?? "";
	if (body.length > MOST_SENT) return { is: "failed", why: "This is too much to be sent at once." };
	if (!navigator.onLine) return { is: "not now", why: NO_CONNECTION, again_in_ms: undefined };
	const sent = Date.now();
	try {
		return await heard_in(await fetch(address, { method: "POST", body,
			headers: { "Idempotency-Key": key, "Content-Type": typeof value === "string" ? "application/octet-stream" : "application/json" } }));
	} catch {
		return ending_of(key, sent);
	}
}

/**
 * @param {Asked} asked
 * @param {(heard: Heard) => void} hear
 * @returns {Running}
 */
function ask_there({ at, name, does, given, version }, hear) {
	const thing = `to/${encodeURIComponent(at)}${name && `/${name}`}`;
	if (does !== "reads") {
		const key = new_key();
		change(thing, given, key).then(hear).catch(reportError);
		// Hanging up doesn't mean it, as a phone does that when it loses its network.
		return { stop: () => void fetch(`calls/${key}/stop`, { method: "POST" }).catch(() => {}), follow_progress: undefined };
	}
	const is_old = is_old_wanted(), aborting = new AbortController(), { signal } = aborting;
	const query = [version && `as=${version}`, given === undefined ? "" : `with=${encodeURIComponent(given)}`].filter(Boolean).join("&");
	const address = thing + (query && `?${query}`);
	const run = async () => {
		if (address.length > MOST) return hear(await change(thing, given, new_key()));
		/** @type {Heard} */
		let heard = { is: "not now", why: NO_CONNECTION, again_in_ms: undefined };
		if (is_old) {
			const old = await get(address, { cache: "only-if-cached", mode: "same-origin", signal }).catch(() => null);
			if (old?.is === "done") hear(old);
			return;
		}
		// Reading can be asked for again.
		for (let i = 0; i < 2; i++) {
			try {
				heard = await get(address, { cache: "no-cache", signal });
				break;
			} catch {
				if (signal.aborted) return hear({ is: "stopped" });
				if (!i) await after(AGAIN_MS);
			}
		}
		hear(signal.aborted ? { is: "stopped" } : heard);
	};
	// An error of who hears it isn't one of the connection.
	run().catch(reportError);
	return { stop: () => aborting.abort(), follow_progress: undefined };
}

/** @returns {Side} */
export function side() {
	return { add: only_there, find: () => undefined, step: () => "", ask: ask_there };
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
