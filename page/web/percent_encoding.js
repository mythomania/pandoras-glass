// Percent-encoding (RFC 3986, 2.1). In a page this replaces lua/web/percent_encoding.lua.
import { bytes_of, text_of } from "./bytes.js";

/** @param {string} text */
export function decoded(text) {
	return text.replace(/(?:%[0-9a-f]{2})+/gi, (run) => text_of(Uint8Array.from(run.slice(1).split("%"), (digits) => parseInt(digits, 16))));
}

/** @param {number} byte */
const encoded = (byte) => `%${byte.toString(16).toUpperCase().padStart(2, "0")}`;

/** @param {string} text */
export function key(text) {
	const out = text.replace(/[\0-\x1f/#%+~]/g, (one) => encoded(one.charCodeAt(0)));
	// Not UTF-8: each byte that isn't ASCII, of which some are halves of pairs here.
	return text.isWellFormed() ? out : out.replace(/[^\0-\x7f]+/g, (some) => [...bytes_of(some)].map(encoded).join(""));
}

/** @param {string} path */
export const file = (path) => `file://${path.replace(/[^\w\-.~/]+/g, (some) => [...bytes_of(some)].map(encoded).join(""))}`;
