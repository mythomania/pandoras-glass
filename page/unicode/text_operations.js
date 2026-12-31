// Text operations that have the same result for UTF-8 and UTF-16. In a page, this replaces lua/unicode/text_operations.lua.

/**
 * @param {string} text
 * @param {string} prefix
 */
export function starts_with(text, prefix) {
	return text.startsWith(prefix);
}

/**
 * Returns the text after a prefix, or undefined if the text doesn't start with it.
 * @param {string} text
 * @param {string} prefix
 */
export function strip_prefix(text, prefix) {
	return text.startsWith(prefix) ? text.slice(prefix.length) : undefined;
}

/**
 * Converts A to Z to lowercase, and nothing else.
 * @param {string} text
 */
export function lowercase_ascii(text) {
	return text.replace(/[A-Z]+/g, (letters) => letters.toLowerCase());
}

/**
 * Converts a to z to uppercase, and nothing else.
 * @param {string} text
 */
export function uppercase_ascii(text) {
	return text.replace(/[a-z]+/g, (letters) => letters.toUpperCase());
}

/**
 * Returns whether the text consists of one or more repetitions of `part`.
 * @param {string} text
 * @param {string} part
 */
export function is_repetition_of(text, part) {
	const repetition_count = text.length / part.length;
	return part !== "" && repetition_count >= 1 && Number.isInteger(repetition_count) && text === part.repeat(repetition_count);
}

/**
 * Returns the first `count` code points, or the whole text if it has fewer.
 * @param {string} text
 * @param {number} count
 */
export function first_code_points(text, count) {
	// A code point has at most two UTF-16 code units.
	return Array.from(text.slice(0, 2 * count)).slice(0, count).join("");
}

/**
 * Returns the last `count` code points, or the whole text if it has fewer.
 * @param {string} text
 * @param {number} count
 */
export function last_code_points(text, count) {
	return count === 0 ? "" : Array.from(text.slice(-2 * count)).slice(-count).join("");
}

const utf8_encoder = new TextEncoder();

/**
 * Returns the length in bytes that the text has in UTF-8.
 * @param {string} text
 */
export function utf8_byte_count(text) {
	return utf8_encoder.encode(text).length;
}
