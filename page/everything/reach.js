// What a page sees of everything (lua/everything/reach.lua), by asking the computer over HTTP.
//
//   there(types) -> a Reach. types: lua/web/described.lua's, of all that can come
import { ask_there } from "../web/asking.js";
import * as json from "../web/json.js";
import { follow } from "../web/told.js";
/** @import { Followed } from "../web/carried.js" */
/** @import { Type } from "../web/described.js" */
/** @import { Json } from "../web/json.js" */
/** @import { Result, Running } from "../results.js" */

/** @typedef {import("../web/carried.js").Holds} Holds */
/** @typedef {{ at: string, type: string, value: Json, holds: Holds }} Found */
/** @typedef {{ value: Json, holds: Holds }} Got */
/**
 * @typedef {object} Reach
 * @property {(at: string, told: (result: Result<Found>) => void) => Running} find
 * @property {(at: string, name: string, given: Json | undefined, told: (result: Result<Got>) => void) => Running} call
 * @property {(at: string, name: string, hear: (heard: Followed) => void) => Running} follow
 * @property {(at: string, name: string, given: Json | undefined) => string} way_of
 * @property {(at: string, key: string) => string} way_beside
 * @property {Map<string, Type>} types
 */

/** @param {string} byte */
const percent = (byte) => `%${byte.charCodeAt(0).toString(16).toUpperCase().padStart(2, "0")}`;

/**
 * A key as a part of an address, as lua/web/reaching.lua writes it.
 * @param {string} text
 */
function escaped(text) {
	const out = text.replace(/[\0-\x1f/#%+~]/g, percent);
	if (text.isWellFormed()) return out;
	// Not UTF-8: each byte that isn't ASCII, of which some are halves of pairs here.
	return out.replace(/[\udc80-\udcff]|[^\0-\x7f]/gu, (one) => {
		const code = one.charCodeAt(0);
		return one.length === 1 && code >= 0xdc80 && code <= 0xdcff ? `%${(code - 0xdc00).toString(16).toUpperCase()}` : encodeURIComponent(one);
	});
}

/** @param {string} at */
const place = (at) => at.split("#", 1)[0] ?? "";

/**
 * @param {Map<string, Type>} types
 * @returns {Reach}
 */
export function there(types) {
	/** The names of the functions that only read, wherever they are. @type {Set<string>} */
	const reads = new Set();
	/** @type {Set<string>} */
	const changes = new Set();
	for (const type of types.values()) {
		if (type.is === "record") for (const { name, does } of type.functions) (does === "reads" ? reads : changes).add(name);
	}
	return {
		types,
		find: (at, told) => ask_there({ at, name: "", does: "reads", given: undefined, version: "" }, (heard) => {
			if (heard.is !== "done") return told(heard);
			if (heard.value === undefined) return told({ is: "failed", why: "The response can't be read." });
			const own = typeof heard.value === "object" && heard.value.is === "object" ? heard.value.fields.get("at") : undefined;
			told({ is: "done", value: { at: typeof own === "string" ? own : at, type: heard.type ?? "", value: heard.value, holds: "content" } });
		}),
		call: (at, name, given, told) => ask_there({
			at, name, does: reads.has(name) && !changes.has(name) ? "reads" : "changes", given: given === undefined ? undefined : json.write_any(given), version: "",
		}, (heard) => {
			if (heard.is !== "done") return told(heard);
			told({ is: "done", value: { value: heard.value ?? { is: "null" }, holds: "content" } });
		}),
		follow: (at, name, hear) => follow(at, name, (heard) => {
			// Once the computer can be reached again, "started" says that something could have been missed. Until then, what is here stays.
			if (heard.is === "interrupted") return;
			hear(heard.is === "heard" ? { is: "heard", value: json.write_any(heard.value), holds: "content" } : heard);
		}),
		way_of: (at, name, given) => place(at) + (name === "list_more" ? "" : `/${name}${given === undefined ? "" : `=${escaped(json.write_any(given))}`}`),
		way_beside: (at, key) => place(at).replace(/[^/]*$/, "") + escaped(key),
	};
}
