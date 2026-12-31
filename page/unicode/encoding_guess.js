// Guesses the encoding of a text. The same algorithm as lua/unicode/encoding_guess.lua, which explains it and its constants.
import * as lists from "./encoding_lists.js";

const MOST = 16384, WESTERN_ONE = "windows-1252", BONUS = 0.05, LEAST_DOUBLE = 0.6, ONLY_SIGNS = 0.9, RARE = 0.3, AHEAD = 0.2;

/** Converts each byte to the character from U+0000 to U+00FF, for use with regular expressions. @param {Uint8Array} bytes */
export function binary_of(bytes) {
	const parts = [];
	for (let at = 0; at < bytes.length; at += 8192) parts.push(String.fromCharCode(...bytes.subarray(at, at + 8192)));
	return parts.join("");
}

const signs = new Set(lists.signs);
/** @typedef {{ encodings: string[], kinds: Map<string, string>, is_latin: boolean }} Known */
/** @type {Known[] | undefined} */
let languages;
function known_languages() {
	return languages ??= lists.languages.map(({ encodings, small, large, often }) => {
		/** @type {Known["kinds"]} */
		const kinds = new Map(), is_often = new Set(often ?? small), upper = [...large];
		[...small].forEach((letter, i) => {
			const one = upper[i];
			kinds.set(letter, is_often.has(letter) ? "often" : "small");
			if (one) kinds.set(one, is_often.has(letter) ? "OFTEN" : "large");
		});
		return { encodings, kinds, is_latin: often === undefined };
	});
}

/** Returns the lines that contain other bytes than ASCII, up to about MOST bytes. Long lines are shortened. @param {Uint8Array} bytes */
function sample_of(bytes) {
	const out = [], next = (/** @type {number} */ from) => {
		while (from < bytes.length && (bytes[from] ?? 0) < 128) from++;
		return from;
	};
	let size = 0, at = next(0);
	while (at < bytes.length && size < MOST) {
		let from = at, stop = bytes.indexOf(10, at);
		if (stop < 0) stop = bytes.length;
		while (from > 0 && at - from < 40 && bytes[from - 1] !== 10) from--;
		if (stop - from > MOST) {
			let cut = from + MOST;
			while (cut > from && (bytes[cut] ?? 0) >= 48) cut--;
			if (cut > from) stop = cut;
		}
		out.push(binary_of(bytes.subarray(from, stop)));
		size += stop - from;
		at = next(stop);
	}
	return out.join("\n");
}

/** @param {string} text @param {Known} one */
function score_of(text, one) {
	let sum = 0, count = 0;
	for (const [, before = "", run = "", after = ""] of text.matchAll(/([\0-\x7f]?)([^\0-\x7f]+)([\0-\x7f]?)/g)) {
		const letters = [...run], in_ascii = /[A-Za-z]/.test(before + after);
		let last = /[a-z]/.test(before) ? "small" : /[A-Z]/.test(before) ? "large" : "", length = 0;
		for (const letter of letters) {
			if (signs.has(letter)) {
				last = "";
				length = 0;
				continue;
			}
			const kind = one.kinds.get(letter);
			count++;
			length++;
			if (!kind) {
				sum--;
				last = "";
				continue;
			}
			const is_large = kind === "large" || kind === "OFTEN";
			sum += kind === "small" || kind === "large" || letters.length === 1 && !in_ascii ? 0.4 : 1;
			if (is_large && last === "small") sum -= 1.5;
			if (one.is_latin ? length > 2 : in_ascii) sum -= 1.2;
			last = is_large ? "large" : "small";
		}
	}
	return count > 0 ? sum / count : undefined;
}

/** @typedef {(a: number, b: number) => boolean} Is */
/** @type {{ id: string, is_usual: Is, is_kana: Is }[]} */
const DOUBLES = [
	{ id: "euc-kr", is_usual: (a, b) => b >= 0xa1 && (a >= 0xb0 && a <= 0xc8 || a === 0xa1 || a === 0xa3), is_kana: () => false },
	{ id: "gb18030", is_usual: (a, b) => b >= 0xa1 && (a >= 0xb0 && a <= 0xd7 || a === 0xa1 || a === 0xa3), is_kana: () => false },
	{ id: "big5", is_usual: (a) => a >= 0xa4 && a <= 0xc6 || a === 0xa1, is_kana: () => false },
	{ id: "shift_jis", is_usual: (a, b) => a >= 0x88 && a <= 0x97 || a === 0x81 || a === 0x82 || a === 0x83 && b <= 0x96, is_kana: (a, b) => a === 0x82 && b >= 0x9f || a === 0x83 && b <= 0x96 },
	{ id: "euc-jp", is_usual: (a) => a >= 0xb0 && a <= 0xcf || a === 0xa1 || a >= 0xa3 && a <= 0xa5, is_kana: (a) => a === 0xa4 || a === 0xa5 },
];

/** @param {string} sample @param {typeof DOUBLES[number]} one @param {(id: string, code: number) => boolean} has */
function double_score(sample, one, has) {
	let count = 0, usual = 0, kana = 0;
	for (const [run] of sample.matchAll(/[\x80-\xff][\x30-\xff]*/g)) {
		let at = 0, row = 0, good = 0;
		while (at < run.length) {
			const a = run.charCodeAt(at), b = at + 1 < run.length ? run.charCodeAt(at + 1) : 0;
			if (a < 128) {
				if (row > 1) usual += good;
				row = good = 0;
				at++;
				continue;
			}
			row++;
			count++;
			if (one.id === "shift_jis" && a >= 0xa1 && a <= 0xdf) {
				good += 0.3;
				at++;
			} else if (one.id === "euc-jp" && a === 0x8e && b >= 0xa1 && b <= 0xdf) {
				good += 0.3;
				at += 2;
			} else if (one.id === "gb18030" && /^[\x81-\xfe][0-9][\x81-\xfe][0-9]/.test(run.slice(at, at + 4))) at += 4;
			else if (b && has(one.id, a * 256 + b)) {
				at += 2;
				if (one.is_usual(a, b)) good++;
				if (one.is_kana(a, b)) kana++;
			} else return undefined;
		}
		if (row > 1) usual += good;
	}
	if (!count) return undefined;
	return usual / count * ((one.id === "shift_jis" || one.id === "euc-jp") && kana / count < 0.05 ? 0.65 : 1);
}

/** @param {Uint8Array} bytes @param {(bytes: Uint8Array, id: string) => string} decode */
function utf16(bytes, decode) {
	if (!bytes.includes(0)) return undefined;
	const sample = bytes.subarray(0, Math.min(4096, bytes.length - bytes.length % 2));
	return ["utf-16le", "utf-16be"].find((id) => {
		const text = decode(sample, id);
		return !/[\0-\x08\x0e-\x1a\x1c-\x1f\x7f]|[\u{10d800}-\u{10dfff}]|[\ufffe\uffff]/u.test(text) && /[ \n]/.test(text);
	});
}

/** @param {string} sample */
function is_mostly_utf8(sample) {
	const rest = sample.replace(/[\xc2-\xdf][\x80-\xbf]/g, "").replace(/[\xe0-\xef][\x80-\xbf]{2}/g, "").replace(/[\xf0-\xf4][\x80-\xbf]{3}/g, "");
	return (sample.match(/[\xc2-\xf4][\x80-\xbf]+/g)?.length ?? 0) > (rest.match(/[\x80-\xff]/g)?.length ?? 0);
}

/**
 * @param {(bytes: Uint8Array, id: string) => string} decode
 * @param {(id: string, code: number) => boolean} has Returns whether an encoding has a character for a two-byte code.
 * @returns {(bytes: Uint8Array, language: string | undefined) => string}
 */
export const guesser = (decode, has) => (bytes, language) => {
	const wide = utf16(bytes, decode);
	if (wide) return wide;
	const sample = sample_of(bytes), sampled = Uint8Array.from(sample, (one) => one.charCodeAt(0));
	if (is_mostly_utf8(sample)) return "utf-8";
	const tag = (language ?? "").replaceAll("_", "-"), of = lists.of_language;
	const usual = of.get(/^[A-Za-z]+-[A-Za-z]+/.exec(tag)?.[0] ?? "") ?? of.get(/^[A-Za-z]+/.exec(tag)?.[0] ?? "") ?? WESTERN_ONE;
	/** @type {string | undefined} */
	let best, most = LEAST_DOUBLE;
	for (const one of DOUBLES) {
		const score = double_score(sample, one, has);
		if (score !== undefined && score + (one.id === usual ? BONUS : 0) > most) [best, most] = [one.id, score + (one.id === usual ? BONUS : 0)];
	}
	most -= AHEAD;
	/** @type {Map<string, string>} */
	const texts = new Map();
	for (const one of known_languages()) for (const id of one.encodings) {
		const text = texts.get(id) ?? decode(sampled, id);
		texts.set(id, text);
		let score = score_of(text, one) ?? (id === usual || id === WESTERN_ONE ? ONLY_SIGNS : undefined);
		if (score === undefined) continue;
		if (id === "macintosh") score -= RARE;
		if (id === usual) score += BONUS;
		if (score > (best ? most : 0)) [best, most] = [id, score];
	}
	return best ?? (DOUBLES.some(({ id }) => id === usual) ? WESTERN_ONE : usual);
};
