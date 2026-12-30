// What a text file has in it besides its text. In a page this replaces lua/pdog/text_files.lua. Bytes are texts as in web/bytes.js: a byte that isn't UTF-8 is an unpaired surrogate.
import { bytes_from_text, text_from_bytes } from "../web/bytes.js";
import * as encodings_ from "../unicode/encodings.js";
import { binary_of } from "../unicode/encoding_guess.js";

/** @typedef {{ mark: string, ends: string }} Form */
/** @typedef {import("../unicode/encodings.js").EncodingInfo} Written */
/** @typedef {{ letter: string, line: number }} Wrong */

export const encodings = encodings_.encoding_list;
export const label = encodings_.label;
export const unwritten = encodings_.new;

/** What the first bytes say by a byte order mark, but for UTF-8. */
const MARKS = [["utf-16le", 0xff, 0xfe], ["utf-16be", 0xfe, 0xff]];
/** For what was cut off: only a byte below 0x30 is always a character of its own. @param {Uint8Array} bytes */
function whole_of(bytes) {
	const at = bytes.findLastIndex((b) => b < 0x30);
	return at < 0 ? bytes : bytes.subarray(0, at + 1);
}
/**
 * @param {string} bytes
 * @param {string | undefined} language
 * @param {number | undefined} most
 * @returns {[string | undefined, boolean]}
 */
export function recognized(bytes, language, most) {
	if (is_text(most === undefined ? bytes : whole_letters(bytes, most))) return ["utf-8", false];
	const all = bytes_from_text(bytes), is_whole = most === undefined || all.length < most, even = is_whole ? all : all.subarray(0, all.length - all.length % 2);
	const marked = MARKS.find(([, a, b]) => all[0] === a && all[1] === b)?.[0];
	if (typeof marked === "string") return [is_text(encodings_.decoded(even, marked)[0]) ? marked : undefined, false];
	const has_zeros = all.includes(0);
	if (bytes.startsWith(MARK) || !has_zeros && all.some((b) => b < 9 || b > 13 && b < 32 && b !== 27)) return [undefined, false];
	const id = encodings_.guessed(is_whole ? all : has_zeros ? even : whole_of(all), language);
	if (has_zeros && !id.startsWith("utf-16")) return [undefined, false];
	return [id, id !== "utf-8"];
}
/** @param {string} bytes @param {string} id @returns {[string, Written]} */
export function decoded(bytes, id) {
	if (id !== "utf-8") return encodings_.decoded(bytes_from_text(bytes), id);
	return bytes.isWellFormed() ? [bytes, unwritten(id)] : encodings_.decoded_utf8(bytes);
}
/** @param {string} content @param {Written} written @returns {[string | undefined, string | undefined, number | undefined]} */
export function encoded(content, written) {
	if (written.id === "utf-8" && written.broken === 0) return [content, undefined, undefined];
	/** @type {string} */
	let bytes;
	if (written.id === "utf-8") bytes = text_from_bytes(bytes_from_text(encodings_.encoded_utf8(content)));
	else {
		const [all, letter] = encodings_.encoded(content, written);
		if (!all) return [undefined, letter, content.slice(0, content.indexOf(letter ?? "")).split("\n").length];
		bytes = text_from_bytes(new Uint8Array(all));
	}
	// What was typed next to bytes that mean nothing can mean something together with them.
	return [decoded(bytes, written.id)[0] === content ? bytes : undefined, undefined, undefined];
}
/** From a place where no character is cut off. @param {string} text */
export function sample(text) {
	const BEFORE = 24, SAMPLE = 72, bytes = bytes_from_text(text), shown = (/** @type {Uint8Array} */ some) => text_from_bytes(new Uint8Array(some));
	if (bytes.subarray(0, 512).includes(0)) return shown(bytes.subarray(0, 2 * SAMPLE));
	const at = Math.max(0, bytes.findIndex((b) => b >= 128));
	let from = at;
	while (from > 0 && at - from < BEFORE && bytes[from - 1] !== 13 && bytes[from - 1] !== 10) from--;
	const some = bytes.subarray(from, from + SAMPLE + 1), end = binary_of(some).search(/[\r\n]/);
	if (end >= 0) return shown(some.subarray(0, end));
	return shown(some.length > SAMPLE ? whole_of(some) : some);
}

const MARK = "\ufeff";

/** @param {string} bytes */
export function is_text(bytes) {
	return bytes.isWellFormed() && !/[\0-\x08\x0e-\x1a\x1c-\x1f]/.test(bytes);
}

/**
 * @param {string} begins
 * @param {number} most
 */
export function whole_letters(begins, most) {
	// At most three bytes of a character can be there without the last one.
	return bytes_from_text(begins).length < most ? begins : begins.replace(/[\udc80-\udcff]{1,3}$/, "");
}

/**
 * @param {string} bytes
 * @returns {[string, Form]}
 */
export function read(bytes) {
	const mark = bytes.startsWith(MARK) ? MARK : "", text = bytes.slice(mark.length);
	const is_windows = text.includes("\r\n") && !/(?<!\r)\n/.test(text);
	return [is_windows ? text.replaceAll("\r\n", "\n") : text, { mark, ends: is_windows ? "\r\n" : "\n" }];
}

/**
 * @param {string} bytes
 * @param {Form} form
 */
export function read_as(bytes, form) {
	const text = bytes.startsWith(MARK) ? bytes.slice(MARK.length) : bytes;
	return form.ends === "\n" ? text : text.replaceAll(form.ends, "\n");
}

/**
 * @param {string} text
 * @param {Form} form
 */
export function write(text, form) {
	return form.mark + (form.ends === "\n" ? text : text.replaceAll("\n", form.ends));
}

// As in the Lua module: a long file comes in several parts, so that no answer has all of it. A text of the page is one string, whatever it came in.
export const PART = 8 * 2 ** 20;
/** Writing in parts isn't offered to a page (lua/pdog/shared_folder.lua). @param {string} _content */
export const is_long = (_content) => false;

/** @typedef {{ content: string, form: Form, written: Written, id: string, is_guess: boolean, sample: string }} Read */
/** @typedef {{ id: string | undefined, is_guess: boolean, language: string | undefined }} ToRead */
/** @typedef {"more" | "again" | "none"} Added */

/** @param {ToRead} to_read */
export function reader(to_read) {
	/** @type {string[]} */
	const parts = [];
	// The bytes of a character that goes on in the next part.
	let rest = "";
	/** @type {Read | undefined} */
	let done;
	/** @param {string} all @returns {"more" | "none"} */
	function end(all) {
		let { id, is_guess } = to_read;
		if (!id || is_guess) {
			const [found, is_only_guess] = recognized(all, to_read.language, undefined);
			if (!found) return "none";
			// Nothing better is known by now than what the person has seen so far.
			if (!is_only_guess || !id) id = found;
			is_guess = is_only_guess;
		}
		const [text, written] = decoded(all, id);
		if (!is_text(text)) return "none";
		const [content, form] = read(text);
		done = { content, form, written, id, is_guess, sample: sample(all) };
		return "more";
	}
	return {
		/** @param {string} bytes @param {boolean} is_last @returns {"more" | "none"} */
		add(bytes, is_last) {
			if (rest) {
				const more = /^[\udc80-\udcff]{0,3}/.exec(bytes)?.[0] ?? "";
				bytes = text_from_bytes(bytes_from_text(rest + more)) + bytes.slice(more.length);
				rest = "";
			}
			if (is_last) return end(parts.join("") + bytes);
			// Most files that aren't texts show it at once, and needn't be read to the end.
			if (!parts.length && (!to_read.id || to_read.is_guess) && !recognized(bytes, to_read.language, 1)[0]) return "none";
			rest = /[\udc80-\udcff]{1,3}$/.exec(bytes)?.[0] ?? "";
			parts.push(bytes.slice(0, bytes.length - rest.length));
			return "more";
		},
		next_id: () => "utf-8",
		/** @returns {Read} */
		finish: () => done ?? { content: "", form: { mark: "", ends: "\n" }, written: unwritten("utf-8"), id: "utf-8", is_guess: false, sample: "" },
	};
}

/**
 * @param {string} content
 * @param {Form} form
 * @param {Written} written
 * @returns {() => [string | undefined, Wrong | undefined]}
 */
export function writer(content, form, written) {
	let is_first = true;
	return () => {
		if (!is_first) return [undefined, undefined];
		is_first = false;
		const [bytes, letter, line] = encoded(write(content, form), written);
		return [bytes, bytes === undefined ? { letter: letter ?? "", line: line ?? 1 } : undefined];
	};
}

// SHA-256 (FIPS 180-4). crypto.subtle only exists where the page came over HTTPS or from localhost, and it can't answer at once.
/** The first 32 bits of the fractional part. @param {number} x */
const fraction = (x) => ((x - Math.floor(x)) * 2 ** 32) | 0;
const PRIMES = [2];
for (let n = 3; PRIMES.length < 64; n += 2) if (PRIMES.every((prime) => n % prime)) PRIMES.push(n);
const K = PRIMES.map((prime) => fraction(Math.cbrt(prime))), BEGIN = PRIMES.slice(0, 8).map((prime) => fraction(Math.sqrt(prime)));
/** @param {number} x @param {number} by */
const turned = (x, by) => (x >>> by) | (x << (32 - by));

/** @param {string} text */
function sha256(text) {
	const bytes = bytes_from_text(text), all = new Uint8Array(Math.ceil((bytes.length + 9) / 64) * 64), view = new DataView(all.buffer);
	all.set(bytes);
	all[bytes.length] = 0x80;
	view.setBigUint64(all.length - 8, BigInt(bytes.length) * 8n);
	const state = Int32Array.from(BEGIN), w = new Int32Array(64);
	for (let at = 0; at < all.length; at += 64) {
		for (let i = 0; i < 64; i++) {
			if (i < 16) {
				w[i] = view.getInt32(at + 4 * i);
				continue;
			}
			const x = w[i - 15] ?? 0, y = w[i - 2] ?? 0;
			w[i] = (w[i - 16] ?? 0) + (turned(x, 7) ^ turned(x, 18) ^ (x >>> 3)) + (w[i - 7] ?? 0) + (turned(y, 17) ^ turned(y, 19) ^ (y >>> 10));
		}
		let [a = 0, b = 0, c = 0, d = 0, e = 0, f = 0, g = 0, h = 0] = state;
		for (let i = 0; i < 64; i++) {
			const one = (h + (turned(e, 6) ^ turned(e, 11) ^ turned(e, 25)) + ((e & f) ^ (~e & g)) + (K[i] ?? 0) + (w[i] ?? 0)) | 0;
			const other = (turned(a, 2) ^ turned(a, 13) ^ turned(a, 22)) + ((a & b) ^ (a & c) ^ (b & c));
			[a, b, c, d, e, f, g, h] = [(one + other) | 0, a, b, c, (d + one) | 0, e, f, g];
		}
		[a, b, c, d, e, f, g, h].forEach((value, i) => state[i] = (state[i] ?? 0) + value);
	}
	return Array.from(state, (value) => (value >>> 0).toString(16).padStart(8, "0")).join("");
}

/** @type {{ text: string, digest: string } | undefined} */
let last;

/** @param {string} text */
export function digest(text) {
	// The same text is asked for again and again.
	if (last?.text !== text) last = { text, digest: sha256(text) };
	return last.digest;
}

/** Of a version of ui/field.js. */
export const digest_of = digest;
/** @param {string} said @param {string} content */
export const is_of = (said, content) => said === content || said === digest(content);

/** @param {string} said @param {string} text */
export function is_digest_of(said, text) { return said === digest(text); }
