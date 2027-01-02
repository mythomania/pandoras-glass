// The page's side of the connection to the objects that the program shares with it. The generated handed.js calls it. The messages are
// described in docs/javascript.md, "WebSocket messages"; lua/web/shared_object_server.lua is the other side.
import { ChangeLog } from "./object_store/change_tracking.js";
import { items, number, text, wrong } from "./values.js";
/** @import { Json } from "./values.js" */

/**
 * The result of a change. why: An error message for the user. unknown: The change may or may not have been made.
 * @typedef {{ discriminator: "done" } | { discriminator: "refused", why: string } | { discriminator: "unknown" }} Ended
 */
/**
 * An error that has no callback of its own.
 * refused, unknown: The result of a change that was made without a callback.
 * failed: A function that reads or answers raised an error in the program.
 * dropped: One or more questions won't be answered, because there is no connection.
 * @typedef {{ discriminator: "refused", why: string } | { discriminator: "unknown" } | { discriminator: "failed" } | { discriminator: "dropped" }} Problem
 */
/**
 * broken: Disconnected; it connects again automatically. stopped: It doesn't connect again.
 * @typedef {{ discriminator: "connecting" } | { discriminator: "here" } | { discriminator: "broken" } | { discriminator: "stopped", why: "wrong" | "not let in" | "other stamp" }} State
 */
/** @typedef {{ send: (message: string) => void, close: () => void }} Wire */
/**
 * @typedef {object} Options
 * @property {(on: { open: () => void, message: (text: string) => void, closed: (code: number) => void }) => Wire} connect
 *   Opens a WebSocket. Calls `closed` once with the close code, also if the connection couldn't be opened. Calls nothing after close().
 * @property {string} stamp The version of the program that this page was built for.
 * @property {() => string} new_id Returns 32 random hexadecimal digits.
 * @property {() => number} now Returns the current time in ms.
 * @property {(ms: number, f: () => void) => () => void} later Calls f after a delay. Returns a function that cancels this.
 * @property {(f: () => void) => void} soon Calls f after the code that is running now, as a microtask does.
 * @property {() => number} random Returns a number from 0 up to, but not including, 1.
 * @property {() => boolean} reload Reloads the page. Returns false if it was already reloaded for this stamp.
 * @property {(problem: Problem) => void} say Reports a problem that has no callback.
 * @property {(message: string) => void} log Logs a message for developers.
 * @property {unknown} [first] Values that were sent with the page, as a list of [thing, name, arguments, value]. They are used for
 *   values that are first read before the first connection is established.
 * @property {string[]} [latest] Changes, such as "kept.save", of which only the newest has to be made. Made without a callback, the
 *   newest call waits until there is a connection. Other changes are refused while the connection is broken.
 */
/** @typedef {ReturnType<typeof line>} Line */

const MOST_READINGS = 4096, MOST_CHANGES = 64, MOST_QUESTIONS = 32;
// Times in ms.
// STILL_THERE: Send a keep-alive after this time without sending anything.
// SILENT: Close the connection after this time without receiving anything.
// KEPT: How long to stay subscribed to a value that isn't read anymore.
// TICK, HURRY: How often these times are checked, normally and while there are more than MOST_READINGS subscriptions.
const STILL_THERE = 15_000, SILENT = 35_000, KEPT = 5_000, TICK = 1000, HURRY = 100;
// LASTED: After a connection that lasted this long, connect again without a delay.
// LONGEST_WAIT: The maximum delay (ms) before connecting again, before the random factor of 0.75 to 1.25.
const LASTED = 10_000, LONGEST_WAIT = 30_000;
// Maximum length of a message, in UTF-16 code units. The program accepts 4 MB.
const MOST_AT_ONCE = 3_800_000;
// WebSocket close codes. AGAIN: The same page has connected again. This page closes its old connection first, so it is an error here.
const WRONG = 4000, NOT_LET_IN = 4001, AGAIN = 4002, OTHER_STAMP = 4003;
/** @type {{ discriminator: "waiting" }} */
const WAITING = { discriminator: "waiting" };
const NO_LINE = "No connection.", TOO_MUCH = "Too much data at once.", FAILED = "Failed. See the app's log.";

/** @param {Options} o */
export function line({ connect, stamp, new_id, now, later, soon, random, reload, say, log, latest = [], first = [] }) {
	const changes = new ChangeLog();
	/**
	 * A subscription to a value. what: The object, the function and the arguments. r: The number of the subscription in this connection,
	 * 0 if it wasn't sent yet. unused: The time in ms at which it was first found that nothing reads the value.
	 * @typedef {{ what: Json[], take: (value: unknown) => void, drop: () => void, r: number, unused: number | undefined }} Reading
	 */
	/** @type {Map<string, Reading>} */
	const readings = new Map();
	/** The values of `first`, by the same keys as `readings`. @type {Map<string, unknown>} */
	const early = new Map();
	for (const one of items(first)) {
		const [thing, name, args, value] = items(one);
		early.set(JSON.stringify([thing, name, args]), value);
	}
	/** @type {Map<number, Reading>} */
	let by_number = new Map();
	/** @type {number[]} */
	let dropped = [];
	/** @typedef {{ what: Json[], take: (value: unknown) => () => void }} Question */
	/** @type {Question[]} */
	let to_ask = [];
	/** @type {Map<number, Question>} */
	let asked = new Map();
	/**
	 * Changes without a result, by number, in ascending order.
	 * @type {Map<number, { name: string, what: Json[], ended: ((how: Ended) => void) | undefined }>}
	 */
	let unanswered = new Map();
	/** By name, the newest call of each change in `latest` that waits for a connection. @type {Map<string, Json[]>} */
	const waiting = new Map();
	// is_full: Some subscriptions weren't sent, because the program accepts at most MOST_READINGS.
	// hurried: How many checks in a row found nothing to unsubscribe from while is_full.
	let is_full = false, hurried = 0, has_logged = false, has_said_lost = false;
	// Numbers of changes. newest: the last one that was made. sent: the last one that was sent in this connection or that the program
	// already had. ever_sent: the last one sent in any connection. known: the last one whose result has arrived. told: the last value of
	// `known` that the program has received.
	let page = new_id(), newest = 0, sent = 0, ever_sent = 0, known = 0, told = 0;
	let next_r = 1, next_q = 1, attempts = 0;
	/** @type {State} */
	let state = { discriminator: "connecting" };
	/** @type {Wire | undefined} */
	let wire;
	let is_open = false, is_soon = false, last_sent = 0, last_heard = 0, here_since = 0;
	/** @type {(() => void) | undefined} */
	let take_back;

	/** @param {State} new_state */
	function become(new_state) {
		if (new_state.discriminator === state.discriminator) return;
		state = new_state;
		changes.record_change("state");
	}
	/** @param {(() => void)[]} calls */
	function run(calls) {
		for (const call of calls) {
			try {
				call();
			} catch (error) {
				// An error in one callback must not prevent the others from being called.
				reportError(error);
			}
		}
	}
	/**
	 * Returns a function that reports the result of a change to its callback, or to `say` if it has none and wasn't done.
	 * @param {((how: Ended) => void) | undefined} ended
	 * @param {Ended} how
	 * @returns {() => void}
	 */
	function end(ended, how) {
		if (ended) return () => ended(how);
		return () => {
			if (how.discriminator !== "done") say(how);
		};
	}

	function flush_soon() {
		if (is_soon) return;
		is_soon = true;
		soon(() => {
			is_soon = false;
			flush();
		});
	}
	/** @param {Json[]} entries */
	function send(entries) {
		/** @type {string[]} */
		let message = [];
		let size = 0;
		for (const entry of entries) {
			const one = JSON.stringify(entry);
			if (size + one.length > MOST_AT_ONCE && message.length > 0) {
				wire?.send(`[${message.join()}]`);
				message = [];
				size = 0;
			}
			message.push(one);
			size += one.length;
		}
		wire?.send(`[${message.join()}]`);
		last_sent = now();
	}
	function flush() {
		if (!is_open) return;
		/** @type {Json[]} */
		const entries = [];
		if (dropped.length > 0) entries.push(["drop", dropped]);
		dropped = [];
		const was_full = is_full;
		is_full = false;
		for (const reading of readings.values()) {
			if (reading.r > 0) continue;
			if (by_number.size >= MOST_READINGS) {
				is_full = true;
				if (!was_full) {
					hurried = 0;
					take_back?.();
					take_back = later(HURRY, tick);
				}
				break;
			}
			reading.r = next_r++;
			by_number.set(reading.r, reading);
			entries.push(["read", reading.r, ...reading.what]);
		}
		if (state.discriminator === "here") {
			for (const [name, what] of waiting) add(name, what, undefined);
			waiting.clear();
			if (known > told) entries.push(["known", known]);
			told = known;
			while (sent < newest && sent < told + MOST_CHANGES) {
				const change = unanswered.get(++sent);
				if (change) entries.push(["change", sent, ...change.what]);
			}
			ever_sent = Math.max(ever_sent, sent);
			while (to_ask.length > 0 && asked.size < MOST_QUESTIONS) {
				const question = to_ask.shift();
				if (!question) break;
				asked.set(next_q, question);
				entries.push(["ask", next_q++, ...question.what]);
			}
		}
		if (entries.length > 0) send(entries);
	}

	/** Unsubscribes from the values that nothing has read for `kept_for` ms. Returns how many these were. @param {number} kept_for */
	function sweep(kept_for) {
		const before = readings.size;
		for (const [key, reading] of readings) {
			if (changes.readers.has(key)) reading.unused = undefined;
			else if (reading.unused === undefined) reading.unused = now();
			else if (now() - reading.unused >= kept_for) {
				readings.delete(key);
				reading.drop();
				if (reading.r > 0) {
					by_number.delete(reading.r);
					dropped.push(reading.r);
				}
			}
		}
		if (dropped.length > 0) flush_soon();
		return before - readings.size;
	}
	function tick() {
		take_back = undefined;
		if (!wire) return;
		if (now() - last_heard >= SILENT) return broke();
		const gone = sweep(is_full ? 0 : KEPT);
		hurried = is_full && gone === 0 ? hurried + 1 : 0;
		// The first check only records which values aren't read, so it never unsubscribes from any.
		const is_stuck = hurried > 2;
		if (is_stuck && !has_logged) {
			has_logged = true;
			log(`more than ${MOST_READINGS} readings are in use at once, so some of them stay without a value`);
		}
		if (is_open && now() - last_sent >= STILL_THERE) send([]);
		take_back = later(is_full && !is_stuck ? HURRY : TICK, tick);
	}

	function start() {
		take_back?.();
		wire = connect({
			open() {
				is_open = true;
				last_heard = now();
				send([["hello", stamp, page, known, ever_sent]]);
				flush();
			},
			message: hear,
			closed(code) {
				wire = undefined;
				if (code === WRONG || code === AGAIN) stop("wrong");
				else if (code === NOT_LET_IN) stop("not let in");
				else if (code === OTHER_STAMP) {
					if (!reload()) stop("other stamp");
				} else broke();
			},
		});
		last_heard = last_sent = now();
		take_back = later(TICK, tick);
	}
	/** Closes the connection and resets everything that is only valid for one connection. */
	function leave() {
		wire?.close();
		wire = undefined;
		is_open = false;
		take_back?.();
		take_back = undefined;
		by_number = new Map();
		dropped = [];
		for (const reading of readings.values()) reading.r = 0;
		next_r = next_q = 1;
		const lost = asked.size + to_ask.length;
		asked = new Map();
		to_ask = [];
		if (lost > 0) say({ discriminator: "dropped" });
	}
	function broke() {
		if (state.discriminator === "here" && now() - here_since >= LASTED) attempts = 0;
		leave();
		become({ discriminator: "broken" });
		const wait = attempts === 0 ? 0 : Math.min(2 ** (attempts - 1) * 1000, LONGEST_WAIT) * (0.75 + random() / 2);
		attempts++;
		take_back = later(wait, start);
	}
	/**
	 * Starts over with a new page ID, because it isn't known whether the changes without a result were made. Those in `latest` without a
	 * callback are made again. Returns functions that report the others as unknown.
	 */
	function forget() {
		/** @type {{ ended: ((how: Ended) => void) | undefined }[]} */
		const lost = [];
		/** @type {Map<string, Json[]>} */
		const again = new Map();
		for (const change of unanswered.values()) {
			if (change.ended || !latest.includes(change.name)) lost.push(change);
			else again.set(change.name, change.what);
		}
		for (const [name, what] of again) if (!waiting.has(name)) waiting.set(name, what);
		unanswered = new Map();
		page = new_id();
		newest = sent = ever_sent = known = told = 0;
		return lost.map(({ ended }) => end(ended, { discriminator: "unknown" }));
	}
	/** Discards the waiting changes and reports that once. Called when it won't connect again. */
	function lose() {
		waiting.clear();
		if (!has_said_lost) say({ discriminator: "refused", why: NO_LINE });
		has_said_lost = true;
	}
	/** @param {"wrong" | "not let in" | "other stamp"} why */
	function stop(why) {
		leave();
		become({ discriminator: "stopped", why });
		run(forget());
		if (waiting.size > 0) lose();
	}

	/** @param {string} message */
	function hear(message) {
		last_heard = now();
		/** @type {(() => void)[]} */
		let calls = [];
		try {
			const entries = items(JSON.parse(message));
			// An answer to the keep-alive shows the program that this page is still open, even if the browser throttles its timers.
			if (entries.length === 0) send([]);
			for (const entry of entries) {
				const parts = items(entry);
				const kind = parts[0];
				if (kind === "hello") {
					if (state.discriminator === "here") wrong();
					if (parts[1] === null) {
						calls = forget();
						leave();
						start();
						break;
					}
					const last = number(parts[1]);
					if (last < known || last > ever_sent) wrong();
					sent = last;
					told = known;
					here_since = now();
					early.clear();
					become({ discriminator: "here" });
				} else if (state.discriminator !== "here") wrong();
				else if (kind === "value") by_number.get(number(parts[1]))?.take(parts[2]);
				else if (kind === "answer") {
					const q = number(parts[1]), question = asked.get(q) ?? wrong();
					asked.delete(q);
					calls.push(question.take(parts[2]));
				} else if (kind === "done" || kind === "refused" || kind === "unknown") {
					const n = number(parts[1]), change = unanswered.get(n) ?? wrong();
					if (n !== known + 1) wrong();
					known = n;
					unanswered.delete(n);
					calls.push(end(change.ended, kind === "refused" ? { discriminator: "refused", why: text(parts[2]) || FAILED } : { discriminator: kind }));
				} else if (kind === "failed" && parts[1] === "ask") {
					asked.delete(number(parts[2]));
					calls.push(() => say({ discriminator: "failed" }));
				} else if (kind === "failed" && parts[1] === "read") calls.push(() => say({ discriminator: "failed" }));
				else wrong();
			}
		} catch (error) {
			reportError(error);
			stop("wrong");
		}
		run(calls);
		flush_soon();
	}

	/**
	 * @param {string} name
	 * @param {Json[]} what
	 * @param {((how: Ended) => void) | undefined} ended
	 */
	function add(name, what, ended) {
		const is_latest = latest.includes(name);
		/** @type {string | undefined} */
		let why;
		if (state.discriminator === "stopped" && is_latest && !ended) return lose();
		if (JSON.stringify(what).length > MOST_AT_ONCE) why = TOO_MUCH;
		else if (state.discriminator === "stopped" || state.discriminator === "broken" && !is_latest) why = NO_LINE;
		if (why !== undefined) return run([end(ended, { discriminator: "refused", why })]);
		if (is_latest && state.discriminator !== "here" && !ended) {
			waiting.set(name, what);
			return;
		}
		unanswered.set(++newest, { name, what, ended });
		flush_soon();
	}

	start();
	return {
		/**
		 * Returns a function that reads a value of the program. It returns the last known value and subscribes to changes. While there is
		 * no value, it returns `waiting`. Changes are reported to the current reader of object_store/change_tracking.
		 * @template T
		 * @param {string} thing
		 * @param {string} name
		 * @param {(value: unknown) => T} reader
		 * @returns {(args: Json[]) => T | { discriminator: "waiting" }}
		 */
		reading(thing, name, reader) {
			/** @type {Map<string, { value: T }>} */
			const values = new Map();
			return (args) => {
				const what = [thing, name, args], key = JSON.stringify(what);
				changes.record_read(key);
				const there = readings.get(key);
				if (there) there.unused = undefined;
				else {
					readings.set(key, {
						what, r: 0, unused: undefined,
						take(value) {
							values.set(key, { value: reader(value) });
							changes.record_change(key);
						},
						drop: () => values.delete(key),
					});
					if (early.has(key)) values.set(key, { value: reader(early.get(key)) });
					flush_soon();
				}
				const here = values.get(key);
				return here ? here.value : WAITING;
			};
		},
		/**
		 * Asks for a value once. Calls go_on at most once, and only after this function has returned.
		 * @template T
		 * @param {string} thing
		 * @param {string} name
		 * @param {Json[]} args
		 * @param {(value: unknown) => T} reader
		 * @param {(value: T) => void} go_on
		 */
		ask(thing, name, args, reader, go_on) {
			if (state.discriminator === "broken" || state.discriminator === "stopped") return say({ discriminator: "dropped" });
			to_ask.push({
				what: [thing, name, args],
				take(value) {
					const answer = reader(value);
					return () => go_on(answer);
				},
			});
			flush_soon();
		},
		/**
		 * Makes a change. Calls `ended` exactly once. Without `ended`, `say` is called if the change isn't done.
		 * @param {string} thing
		 * @param {string} name
		 * @param {Json[]} args
		 * @param {(how: Ended) => void} [ended]
		 */
		change(thing, name, args, ended) {
			add(`${thing}.${name}`, [thing, name, args], ended);
		},
		/** @returns {State} */
		state() {
			changes.record_read("state");
			return state;
		},
		/** Connects again immediately instead of waiting for the delay. Has no effect unless the connection is broken. */
		again() {
			if (state.discriminator === "broken" && !wire) start();
		},
	};
}
