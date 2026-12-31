// Text operations that have the same result for UTF-8 and UTF-16. In a page, this replaces lua/unicode/text_operations.lua.

/**
 * @param {string} text
 * @param {string} beginning
 */
export function starts(text, beginning) {
	return text.startsWith(beginning);
}

/**
 * Returns the text after a prefix, or undefined if it doesn't start with that.
 * @param {string} text
 * @param {string} beginning
 */
export function strip_prefix(text, beginning) {
	return text.startsWith(beginning) ? text.slice(beginning.length) : undefined;
}

/**
 * Converts A to Z to lowercase, and nothing else.
 * @param {string} text
 */
export function fold(text) {
	return text.replace(/[A-Z]+/g, (letters) => letters.toLowerCase());
}

/**
 * Converts a to z to uppercase, and nothing else.
 * @param {string} text
 */
export function capital(text) {
	return text.replace(/[a-z]+/g, (letters) => letters.toUpperCase());
}

/**
 * Returns whether the text consists of one or more repetitions of `part`.
 * @param {string} text
 * @param {string} part
 */
export function is_repetition_of(text, part) {
	const times = text.length / part.length;
	return part !== "" && times >= 1 && Number.isInteger(times) && text === part.repeat(times);
}

/**
 * Returns the first `count` characters (code points), or the whole text if it has fewer.
 * @param {string} text
 * @param {number} count
 */
export function first_characters(text, count) {
	// A character has at most two UTF-16 code units.
	return Array.from(text.slice(0, 2 * count)).slice(0, count).join("");
}

/**
 * Returns the last `count` characters (code points), or the whole text if it has fewer. For 0, it returns the whole text, unlike the Lua
 * module.
 * @param {string} text
 * @param {number} count
 */
export function last_characters(text, count) {
	return Array.from(text.slice(-2 * count)).slice(-count).join("");
}

const utf8 = new TextEncoder();

/**
 * Returns the length in UTF-8 bytes.
 * @param {string} text
 */
export function size(text) {
	return utf8.encode(text).length;
}
