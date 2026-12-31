// Percent-encoding for URLs (RFC 3986, section 2.1). In a page, this replaces lua/web/percent_encoding.lua, which describes the functions.
import { bytes_from_text, text_from_bytes } from "./bytes.js";

/** @param {string} text */
export function decode(text) {
	return text.replace(/(?:%[0-9a-f]{2})+/gi, (run) => text_from_bytes(Uint8Array.from(run.slice(1).split("%"), (digits) => parseInt(digits, 16))));
}

/** @param {number} byte */
const encode_byte = (byte) => `%${byte.toString(16).toUpperCase().padStart(2, "0")}`;

/** @param {string} text */
export function encode_resource_address_part(text) {
	const out = text.replace(/[\0-\x1f/#%+~]/g, (one) => encode_byte(one.charCodeAt(0)));
	// A lone surrogate represents a byte that isn't valid UTF-8. Then all bytes that aren't ASCII are encoded, as in Lua.
	return text.isWellFormed() ? out : out.replace(/[^\0-\x7f]+/g, (some) => [...bytes_from_text(some)].map(encode_byte).join(""));
}

/** @param {string} path */
export const file_url_from_path = (path) => `file://${path.replace(/[^\w\-.~/]+/g, (some) => [...bytes_from_text(some)].map(encode_byte).join(""))}`;
