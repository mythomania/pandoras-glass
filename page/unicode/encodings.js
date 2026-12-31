// Decodes and encodes texts in other encodings than UTF-8. In a page, this replaces lua/unicode/encodings.lua, which describes how invalid
// bytes are represented. The tables are made with the browser's TextDecoder. Bytes are Uint8Arrays here.
import { guesser } from "./encoding_guess.js";
import * as lists from "./encoding_lists.js";

/**
 * codes: For characters that have several codes, the one that this text uses. broken: The number of invalid bytes, or code units in UTF-16.
 * @typedef {{ id: string, codes: Map<string, number>, broken: number }} EncodingInfo
 */
/**
 * The characters of an encoding. A code is a number: one byte, or the first byte * 256 + the second. of: Characters by code. back: The code
 * to write for each character. several: Characters that have more than one code, or one that is only read.
 * @typedef {{ of: Map<number, string>, back: Map<string, number>, several: Set<string> }} Pairs
 */

export const encoding_list = lists.encoding_list;
/** @param {string} id */
export const label = (id) => encoding_list.find((one) => one.id === id)?.label ?? id;
/** @param {string} id @returns {EncodingInfo} */
const new_own = (id) => ({ id, codes: new Map(), broken: 0 });
export { new_own as new };

const RAW_AT = 0xf700, HALF = 0x100000, ODD = 0x10e000, UNKNOWN = "\ufffd";
/** @param {number} byte */
const raw = (byte) => String.fromCharCode(RAW_AT + byte);
/** @param {string} letter */
const is_raw = (letter) => letter >= "\uf780" && letter <= "\uf7ff" && letter.length === 1;

/** @param {string} id */
const is_wide = (id) => id === "utf-16le" || id === "utf-16be";
const DOUBLES = new Set(["shift_jis", "euc-jp", "gb18030", "big5", "euc-kr"]);

/** @type {Map<string, Pairs>} */
const tables = new Map();
/** @param {string} id */
function table(id) {
	const known = tables.get(id);
	if (known) return known;
	/** @type {Pairs} */
	const made = { of: new Map(), back: new Map(), several: new Set() }, { of, back, several } = made;
	tables.set(id, made);
	const decoder = new TextDecoder(id);
	/** @param {number} code @param {string} letter */
	const add = (code, letter, is_only_read = false, is_last = false) => {
		if (letter === UNKNOWN || is_raw(letter) || [...letter].length !== 1) return;
		of.set(code, letter);
		if (is_only_read || back.has(letter)) several.add(letter);
		if (!is_only_read && (!back.has(letter) || is_last)) back.set(letter, code);
	};
	if (!DOUBLES.has(id)) {
		for (let b = 128; b < 256; b++) add(b, decoder.decode(Uint8Array.of(b)));
		return made;
	}
	if (id === "shift_jis") for (let b = 0xa1; b <= 0xdf; b++) add(b, decoder.decode(Uint8Array.of(b)));
	const codes = [], bytes = [];
	for (let lead = 0x81; lead <= 0xfe; lead++) for (let trail = 0x40; trail <= 0xfe; trail++) {
		codes.push(lead * 256 + trail);
		// A line feed is never the second byte of a code, so each result is on its own line.
		bytes.push(lead, trail, 10);
	}
	decoder.decode(Uint8Array.from(bytes)).split("\n").forEach((letter, i) => {
		const code = codes[i], lead = (code ?? 0) >> 8;
		if (code === undefined || id === "shift_jis" && lead >= 0xa1 && lead <= 0xdf) return;
		// The standard specifies which of several codes is written: https://encoding.spec.whatwg.org/#index-big5-pointer and
		// #index-shift_jis-pointer
		add(code, letter, id === "big5" && lead < 0xa1 || id === "shift_jis" && (lead === 0xed || lead === 0xee), id === "big5" && "═╞╡╪十卅".includes(letter));
	});
	return made;
}

/**
 * Pointers of the four-byte codes of GB 18030 (https://encoding.spec.whatwg.org/#gb18030-index). Those below FOURS are looked up in a
 * table. PLANES is the pointer of U+10000, from which on pointers and code points are consecutive.
 */
const FOURS = 39420, PLANES = 189000;
/** @param {number} at */
const four_of = (at) => [0x81 + Math.floor(at / 12600), 0x30 + Math.floor(at / 1260) % 10, 0x81 + Math.floor(at / 10) % 126, 0x30 + at % 10];
/** @type {{ of: string[], back: Map<string, number> } | undefined} */
let fours;
function four_table() {
	if (fours) return fours;
	const bytes = new Uint8Array(FOURS * 5).fill(10), back = new Map();
	for (let at = 0; at < FOURS; at++) bytes.set(four_of(at), at * 5);
	const of = new TextDecoder("gb18030").decode(bytes).split("\n"), two = table("gb18030").back;
	of.forEach((letter, at) => {
		if (letter === UNKNOWN || is_raw(letter) || two.has(letter) || [...letter].length !== 1) of[at] = "";
		else if (!back.has(letter)) back.set(letter, at);
	});
	return fours = { of, back };
}

/** @param {Uint8Array} bytes @param {EncodingInfo} own */
function decoded_codes(bytes, own) {
	const { id, codes } = own, { of, several } = table(id), is_double = DOUBLES.has(id), ascii = new TextDecoder();
	/** @type {string[]} */
	const out = [];
	let at = 0;
	while (at < bytes.length) {
		const b = bytes[at] ?? 0;
		if (b < 128) {
			let to = at + 1;
			while (to < bytes.length && (bytes[to] ?? 0) < 128) to++;
			out.push(ascii.decode(bytes.subarray(at, to)));
			at = to;
			continue;
		}
		const [, c = 0, d = 0, e = 0] = bytes.subarray(at, at + 4), is_digit = (/** @type {number} */ x) => x >= 0x30 && x <= 0x39;
		/** @type {string | undefined} */
		let letter, size = 2;
		if (!is_double || id === "shift_jis" && b >= 0xa1 && b <= 0xdf) [size, letter] = [1, of.get(b)];
		else if (id === "gb18030" && is_digit(c) && d >= 0x81 && d <= 0xfe && is_digit(e)) {
			size = 4;
			const pointer = (((b - 0x81) * 10 + c - 0x30) * 126 + d - 0x81) * 10 + e - 0x30, point = 0x10000 + pointer - PLANES;
			letter = pointer < PLANES ? four_table().of[pointer] : point <= 0x10ffff ? String.fromCodePoint(point) : undefined;
		} else {
			const code = b * 256 + c;
			letter = of.get(code);
			if (letter && several.has(letter)) {
				const used = codes.get(letter);
				if (used === undefined) codes.set(letter, code);
				// The text has already used another code for this character, and only one can be written. Treat it as invalid.
				else if (used !== code) letter = undefined;
			}
		}
		if (!letter) {
			own.broken++;
			[size, letter] = [1, raw(b)];
		}
		out.push(letter);
		at += size;
	}
	return out.join("");
}

/** @param {Uint8Array} bytes @param {EncodingInfo} own */
function decoded_wide(bytes, own) {
	const count = bytes.length >> 1, view = new DataView(bytes.buffer, bytes.byteOffset), parts = [];
	for (let at = 0; at < count; at += 8192) parts.push(String.fromCharCode(...Array.from({ length: Math.min(8192, count - at) }, (_, i) => view.getUint16(2 * (at + i), own.id === "utf-16le"))));
	const text = parts.join("").replace(/[\ud800-\udfff]|[\u{10d800}-\u{10e0ff}]/gu, (one) => {
		own.broken += one.length;
		return one.split("").map((half) => String.fromCodePoint(HALF + half.charCodeAt(0))).join("");
	});
	if (bytes.length % 2 === 0) return text;
	own.broken++;
	return text + String.fromCodePoint(ODD + (bytes.at(-1) ?? 0));
}

/**
 * Decodes bytes in any encoding except UTF-8. Returns the text, and what `encoded` needs to restore the same bytes.
 * @param {Uint8Array} bytes
 * @param {string} id
 * @returns {[string, EncodingInfo]}
 */
export function decoded(bytes, id) {
	const own = new_own(id);
	return [is_wide(id) ? decoded_wide(bytes, own) : decoded_codes(bytes, own), own];
}

/**
 * Encodes a text in any encoding except UTF-8. Returns the bytes, or undefined and the character that can't be encoded.
 * @param {string} text
 * @param {EncodingInfo} own
 * @returns {[Uint8Array | undefined, string | undefined]}
 */
export function encoded(text, own) {
	const { id, codes } = own;
	/** @type {number[]} */
	const out = [];
	if (is_wide(id)) {
		const last = /[\u{10e000}-\u{10e0ff}]$/u.exec(text)?.[0], whole = last ? text.slice(0, -2) : text, wrong = /[\u{10e000}-\u{10e0ff}]/u.exec(whole)?.[0];
		if (wrong) return [undefined, wrong];
		const units = whole.replace(/[\u{10d800}-\u{10dfff}]/gu, (one) => String.fromCharCode((one.codePointAt(0) ?? 0) - HALF));
		const bytes = new Uint8Array(2 * units.length + (last ? 1 : 0)), view = new DataView(bytes.buffer);
		for (let i = 0; i < units.length; i++) view.setUint16(2 * i, units.charCodeAt(i), id === "utf-16le");
		if (last) bytes[bytes.length - 1] = (last.codePointAt(0) ?? 0) - ODD;
		return [bytes, undefined];
	}
	const { back } = table(id);
	for (const letter of text) {
		const point = letter.codePointAt(0) ?? 0, code = point < 128 ? point : codes.get(letter) ?? back.get(letter) ?? (is_raw(letter) ? point - RAW_AT : undefined);
		if (code === undefined) {
			const pointer = id !== "gb18030" ? undefined : point >= 0x10000 ? PLANES + point - 0x10000 : four_table().back.get(letter);
			if (pointer === undefined) return [undefined, letter];
			out.push(...four_of(pointer));
		} else if (code > 255) out.push(code >> 8, code & 255);
		else out.push(code);
	}
	return [Uint8Array.from(out), undefined];
}

/**
 * Replaces the lone surrogates that represent invalid bytes in UTF-8 (page/web/bytes.js) with U+F780 to U+F7FF, as in other encodings.
 * @param {string} bytes
 * @returns {[string, EncodingInfo]}
 */
export function decoded_utf8(bytes) {
	const own = new_own("utf-8"), encoder = new TextEncoder();
	const text = bytes.replace(/[\udc80-\udcff]|[\uf780-\uf7ff]/gu, (one) => {
		const code = one.charCodeAt(0), some = code < 0xe000 ? [code - 0xdc00] : [...encoder.encode(one)];
		own.broken += some.length;
		return some.map(raw).join("");
	});
	return [text, own];
}
/** Inverse of decoded_utf8. @param {string} text */
export const encoded_utf8 = (text) => text.replace(/[\uf780-\uf7ff]/g, (one) => String.fromCharCode(one.charCodeAt(0) - RAW_AT + 0xdc00));

export const guessed = guesser((bytes, id) => decoded(bytes, id)[0], (id, code) => table(id).of.has(code));
