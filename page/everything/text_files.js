// What a text file has in it besides its text. In a page this replaces lua/everything/text_files.lua. Bytes are texts as in web/bytes.js: a byte that isn't UTF-8 is an unpaired surrogate.
import { bytes_of, text_of } from "../web/bytes.js";

/** @typedef {{ mark: string, ends: string }} Form */
/** @typedef {{ id: string, codes: Map<string, string>, broken: number }} Written */

// Only UTF-8: a browser reads other encodings, but doesn't write them.
export const encodings = [{ id: "utf-8", label: "Unicode (UTF-8)" }];
export const label = () => "Unicode (UTF-8)";
/** @param {string} id @returns {Written} */
export const unwritten = (id) => ({ id, codes: new Map(), broken: 0 });
/**
 * @param {string} bytes
 * @param {string | undefined} _language
 * @param {number | undefined} most
 * @returns {[string | undefined, boolean]}
 */
export function recognized(bytes, _language, most) {
	return [is_text(most === undefined ? bytes : whole_letters(bytes, most)) ? "utf-8" : undefined, false];
}
/** @param {string} bytes @param {string} id @returns {[string, Written]} */
export const decoded = (bytes, id) => [bytes, unwritten(id)];
/** @param {string} content @returns {[string | undefined, string | undefined, number | undefined]} */
export const encoded = (content) => [content, undefined, undefined];
/** @param {string} bytes */
export const sample = (bytes) => bytes.slice(0, 72);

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
	return bytes_of(begins).length < most ? begins : begins.replace(/[\udc80-\udcff]{1,3}$/, "");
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
/** Writing in parts isn't offered to a page (lua/everything/shared_folder.lua). @param {string} _content */
export const is_long = (_content) => false;

/** @typedef {{ content: string, form: Form, written: Written, id: string, is_guess: boolean, sample: string }} Read */

/** @param {{ id: string | undefined, is_guess: boolean, language: string | undefined }} _to_read */
export function reader(_to_read) {
	/** @type {string[]} */
	const parts = [];
	// The bytes of a character that goes on in the next part.
	let rest = "";
	return {
		/** @param {string} bytes @param {boolean} is_last @returns {"more" | "none"} */
		add(bytes, is_last) {
			if (rest) {
				const more = /^[\udc80-\udcff]{0,3}/.exec(bytes)?.[0] ?? "";
				bytes = text_of(bytes_of(rest + more)) + bytes.slice(more.length);
				rest = "";
			}
			if (!is_last) {
				rest = /[\udc80-\udcff]{1,3}$/.exec(bytes)?.[0] ?? "";
				bytes = bytes.slice(0, bytes.length - rest.length);
			}
			if (!is_text(bytes)) return "none";
			parts.push(bytes);
			return "more";
		},
		next_id: () => "utf-8",
		/** @returns {Read} */
		finish() {
			const all = parts.join(""), [content, form] = read(all);
			return { content, form, written: unwritten("utf-8"), id: "utf-8", is_guess: false, sample: sample(all) };
		},
	};
}

/**
 * @param {string} content
 * @param {Form} form
 * @param {Written} _written
 * @returns {() => [string | undefined, undefined]}
 */
export function writer(content, form, _written) {
	/** @type {string | undefined} */
	let left = write(content, form);
	return () => {
		const bytes = left;
		left = undefined;
		return [bytes, undefined];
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
	const bytes = bytes_of(text), all = new Uint8Array(Math.ceil((bytes.length + 9) / 64) * 64), view = new DataView(all.buffer);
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
