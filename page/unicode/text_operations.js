// Operations on text that mean the same in UTF-8 and in UTF-16. In a page this stands for lua/unicode/text_operations.lua.

/**
 * @param {string} text
 * @param {string} beginning
 */
export function starts(text, beginning) {
	return text.startsWith(beginning);
}

/**
 * What follows that beginning, or undefined if it begins with something else.
 * @param {string} text
 * @param {string} beginning
 */
export function strip_prefix(text, beginning) {
	return text.startsWith(beginning) ? text.slice(beginning.length) : undefined;
}

/**
 * Small letters for A to Z, and nothing else.
 * @param {string} text
 */
export function fold(text) {
	return text.replace(/[A-Z]+/g, (letters) => letters.toLowerCase());
}

/**
 * Capital letters for a to z, and nothing else.
 * @param {string} text
 */
export function capital(text) {
	return text.replace(/[a-z]+/g, (letters) => letters.toUpperCase());
}

/**
 * Whether text is part again and again, at least once.
 * @param {string} text
 * @param {string} part
 */
export function is_repetition_of(text, part) {
	const times = text.length / part.length;
	return part !== "" && times >= 1 && Number.isInteger(times) && text === part.repeat(times);
}

/**
 * Its first characters, that many or all it has.
 * @param {string} text
 * @param {number} count
 */
export function first_characters(text, count) {
	// A character is one or two units.
	return Array.from(text.slice(0, 2 * count)).slice(0, count).join("");
}

/**
 * Its last characters, likewise.
 * @param {string} text
 * @param {number} count
 */
export function last_characters(text, count) {
	return Array.from(text.slice(-2 * count)).slice(-count).join("");
}

const utf8 = new TextEncoder();

/**
 * How many bytes it takes in UTF-8.
 * @param {string} text
 */
export function size(text) {
	return utf8.encode(text).length;
}
