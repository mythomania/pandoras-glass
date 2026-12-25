// The line of line.js over a WebSocket, with the clock, the timers and the network of a browser.
import { line } from "./line.js";
/** @import { Options } from "./line.js" */

/** For which stamp the page was loaded again, so that it isn't done over and over. */
const LOADED_FOR = "loaded for another stamp than";

/** What came with the page: a list of [thing, name, arguments, value]. */
const FIRST = 'head > script[type="application/json"]';

/** @param {Pick<Options, "stamp" | "say" | "latest">} o */
export function live({ stamp, say, latest = [] }) {
	const the_line = line({
		stamp, say, latest, first: JSON.parse(document.querySelector(FIRST)?.textContent ?? "[]"),
		log: (message) => console.warn(message),
		connect(on) {
			const at = new URL("line", location.href);
			at.protocol = at.protocol === "https:" ? "wss:" : "ws:";
			const socket = new WebSocket(at);
			const listening = new AbortController(), { signal } = listening;
			socket.addEventListener("open", on.open, { signal });
			socket.addEventListener("message", ({ data }) => on.message(String(data)), { signal });
			socket.addEventListener("close", ({ code }) => on.closed(code), { signal });
			return {
				send: (message) => socket.send(message),
				close() {
					listening.abort();
					socket.close();
				},
			};
		},
		new_id: () => Array.from(crypto.getRandomValues(new Uint8Array(16)), (byte) => byte.toString(16).padStart(2, "0")).join(""),
		now: () => performance.now(),
		later(ms, f) {
			const timer = setTimeout(f, ms);
			return () => clearTimeout(timer);
		},
		soon: queueMicrotask,
		random: Math.random,
		reload() {
			if (sessionStorage.getItem(LOADED_FOR) === stamp) return false;
			sessionStorage.setItem(LOADED_FOR, stamp);
			location.reload();
			return true;
		},
	});
	addEventListener("online", the_line.again);
	document.addEventListener("visibilitychange", () => {
		if (document.visibilityState === "visible") the_line.again();
	});
	return the_line;
}
