// Converts a text to a form for searching, in which texts that a user considers the same are equal. In a page, this replaces
// lua/unicode/search_folding.lua, which describes the result. It uses the browser's Unicode data, so rare characters can differ: don't
// store the result or compare it with that of the Lua module.

const REMOVED_MARKS = /(\u0438)\u0306|[\u0300-\u036f\u0591-\u05c7\u0610-\u061a\u064b-\u065f\u0670]/g;
/** Letters that Unicode doesn't decompose. */
const LETTER_REPLACEMENTS = { ß: "ss", ø: "o", đ: "d", ł: "l", æ: "ae", œ: "oe", ς: "σ", ı: "i" };

/**
 * @param {string} text
 * @returns {string}
 */
export function fold_for_search(text) {
	if (/^[\x20-\x7e]*$/.test(text)) return text.toLowerCase().replace(/ +/g, " ");
	return text
		.toLowerCase()
		.normalize("NFKD")
		.replace(REMOVED_MARKS, (_, cyrillic_i) => (cyrillic_i ? "\u0439" : ""))
		.toLowerCase()
		.replace(/[ßøđłæœςı]/g, (letter) => LETTER_REPLACEMENTS[/** @type {keyof typeof LETTER_REPLACEMENTS} */ (letter)])
		.normalize("NFC")
		.replace(/[\u30a1-\u30f6]/g, (katakana) => String.fromCharCode(katakana.charCodeAt(0) - 0x60))
		.replace(/\0+/g, "")
		.replace(/\s+/g, " ");
}
