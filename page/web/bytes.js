// Converts between bytes and strings. A page represents bytes that aren't valid UTF-8 as lone surrogates, U+DC00 plus the byte, as
// serialize_surrogateescape_text in lua/web/json.lua does.

const strict = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }), encoder = new TextEncoder();

/**
 * Returns the length in bytes of the UTF-8 character at an offset, or 0 if there is no valid one (RFC 3629, section 4).
 * @param {Uint8Array} bytes
 * @param {number} at
 */
function length_at(bytes, at) {
	const first = bytes[at] ?? 0, second = bytes[at + 1] ?? 0;
	if (first < 0x80) return 1;
	const length = first >= 0xc2 && first < 0xe0 ? 2 : first >= 0xe0 && first < 0xf0 ? 3 : first >= 0xf0 && first < 0xf5 ? 4 : 0;
	for (let i = 1; i < length; i++) if (((bytes[at + i] ?? 0) & 0xc0) !== 0x80) return 0;
	const is_wrong = first === 0xe0 && second < 0xa0 || first === 0xed && second > 0x9f || first === 0xf0 && second < 0x90 || first === 0xf4 && second > 0x8f;
	return is_wrong ? 0 : length;
}

/** @param {Uint8Array<ArrayBuffer>} bytes */
export function text_from_bytes(bytes) {
	try {
		return strict.decode(bytes);
	} catch {
		const parts = [];
		let from = 0, at = 0;
		while (at < bytes.length) {
			const length = length_at(bytes, at);
			if (!length) {
				parts.push(strict.decode(bytes.subarray(from, at)), String.fromCharCode(0xdc00 + (bytes[at] ?? 0)));
				from = at + 1;
			}
			at += length || 1;
		}
		parts.push(strict.decode(bytes.subarray(from)));
		return parts.join("");
	}
}

/**
 * Inverse of text_from_bytes. Other lone surrogates become U+FFFD.
 * @param {string} text
 */
export function bytes_from_text(text) {
	if (text.isWellFormed()) return encoder.encode(text);
	const bytes = new Uint8Array(text.length * 3);
	let at = 0;
	for (const part of text.split(/([\udc80-\udcff]+)/u)) {
		const first = part.charCodeAt(0);
		if (first >= 0xdc80 && first <= 0xdcff) for (let i = 0; i < part.length; i++) bytes[at++] = part.charCodeAt(i) - 0xdc00;
		else at += encoder.encodeInto(part, bytes.subarray(at)).written;
	}
	return bytes.slice(0, at);
}
