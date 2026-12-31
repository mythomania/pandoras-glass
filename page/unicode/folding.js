// Converts a text to a form for searching, in which equivalent texts are the same. In a page, this replaces lua/unicode/folding.lua, which
// describes the result. It uses the browser's Unicode data, so rare characters can differ: don't store the result or compare it with that
// of the Lua module.

const MARKS = /(\u0438)\u0306|[\u0300-\u036f\u0591-\u05c7\u0610-\u061a\u064b-\u065f\u0670]/g;
const OTHERS = { ß: "ss", ø: "o", đ: "d", ł: "l", æ: "ae", œ: "oe", ς: "σ", ı: "i" };

/**
 * @param {string} text
 * @returns {string}
 */
export default function fold(text) {
	if (/^[\x20-\x7e]*$/.test(text)) return text.toLowerCase().replace(/ +/g, " ");
	return text
		.toLowerCase()
		.normalize("NFKD")
		.replace(MARKS, (_, short) => (short ? "\u0439" : ""))
		.toLowerCase()
		.replace(/[ßøđłæœςı]/g, (one) => OTHERS[/** @type {keyof typeof OTHERS} */ (one)])
		.normalize("NFC")
		.replace(/[\u30a1-\u30f6]/g, (one) => String.fromCharCode(one.charCodeAt(0) - 0x60))
		.replace(/\0+/g, "")
		.replace(/\s+/g, " ");
}
