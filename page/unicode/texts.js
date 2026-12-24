// Operations on text that mean the same in UTF-8 and in UTF-16. In a page this stands for lua/unicode/texts.lua.

/**
 * @param {string} text
 * @param {string} beginning
 */
export function starts(text, beginning) {
	return text.startsWith(beginning);
}

/**
 * Small letters for A to Z, and nothing else.
 * @param {string} text
 */
export function fold(text) {
	return text.replace(/[A-Z]+/g, (letters) => letters.toLowerCase());
}

/**
 * Whether text is part again and again, at least once.
 * @param {string} text
 * @param {string} part
 */
export function repeats(text, part) {
	const times = text.length / part.length;
	return part !== "" && times >= 1 && Number.isInteger(times) && text === part.repeat(times);
}
