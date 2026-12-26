// Writing JSON, for lua/web/carried.lua. In a page this stands for lua/web/json.lua: a value that was read is as the browser's JSON has it.
/** @typedef {unknown} Json */

/**
 * Also halves of pairs, which stand for the bytes of a name that isn't UTF-8.
 * @param {string} text
 */
export function any_text(text) {
	return JSON.stringify(text);
}

/** @param {number} n */
export function number(n) {
	if (!Number.isFinite(n)) throw new Error("a number that JSON doesn't have");
	return JSON.stringify(n);
}
