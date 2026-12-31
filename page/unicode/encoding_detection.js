// Guesses the encoding of a text. The same algorithm as lua/unicode/encoding_detection.lua, which explains it and its constants.
import * as lists from "./encoding_lists.js";

const MAX_SAMPLE_BYTES = 16384, WESTERN_ENCODING_ID = "windows-1252";
const USER_LANGUAGE_BONUS = 0.05, MIN_MULTIBYTE_SCORE = 0.6, NEUTRAL_SCORE = 0.9, MACINTOSH_PENALTY = 0.3, MULTIBYTE_ADVANTAGE = 0.2;

/** Converts each byte to the character from U+0000 to U+00FF, for use with regular expressions. @param {Uint8Array} bytes */
export function binary_string_from_bytes(bytes) {
	const parts = [];
	for (let index = 0; index < bytes.length; index += 8192) parts.push(String.fromCharCode(...bytes.subarray(index, index + 8192)));
	return parts.join("");
}

const neutral_characters = new Set(lists.language_neutral_characters);
/** @typedef {{ candidate_encoding_ids: string[], letter_form_by_letter: Map<string, string>, is_latin_script: boolean }} LetterForms */
/** @type {LetterForms[] | undefined} */
let loaded_letter_forms;
function get_letter_forms() {
	return loaded_letter_forms ??= lists.letters_by_language.map(({ encoding_ids, lowercase_letters, uppercase_letters, frequent_letters }) => {
		/** @type {LetterForms["letter_form_by_letter"]} */
		const letter_form_by_letter = new Map(), frequent_letter_set = new Set(frequent_letters ?? lowercase_letters), uppercase_list = [...uppercase_letters];
		[...lowercase_letters].forEach((letter, index) => {
			const uppercase_letter = uppercase_list[index], is_frequent = frequent_letter_set.has(letter);
			letter_form_by_letter.set(letter, is_frequent ? "frequent_lowercase" : "lowercase");
			if (uppercase_letter) letter_form_by_letter.set(uppercase_letter, is_frequent ? "frequent_uppercase" : "uppercase");
		});
		return { candidate_encoding_ids: encoding_ids, letter_form_by_letter, is_latin_script: frequent_letters === undefined };
	});
}

/** Returns the lines that contain other bytes than ASCII, up to about MAX_SAMPLE_BYTES. Long lines are shortened. @param {Uint8Array} bytes */
function extract_non_ascii_lines(bytes) {
	const parts = [], find_non_ascii = (/** @type {number} */ index) => {
		while (index < bytes.length && (bytes[index] ?? 0) < 128) index++;
		return index;
	};
	let sample_byte_count = 0, index = find_non_ascii(0);
	while (index < bytes.length && sample_byte_count < MAX_SAMPLE_BYTES) {
		let start_index = index, end_index = bytes.indexOf(10, index);
		if (end_index < 0) end_index = bytes.length;
		while (start_index > 0 && index - start_index < 40 && bytes[start_index - 1] !== 10) start_index--;
		if (end_index - start_index > MAX_SAMPLE_BYTES) {
			let cut_index = start_index + MAX_SAMPLE_BYTES;
			while (cut_index > start_index && (bytes[cut_index] ?? 0) >= 48) cut_index--;
			if (cut_index > start_index) end_index = cut_index;
		}
		parts.push(binary_string_from_bytes(bytes.subarray(start_index, end_index)));
		sample_byte_count += end_index - start_index;
		index = find_non_ascii(end_index);
	}
	return parts.join("\n");
}

/** @param {string} text @param {LetterForms} letter_forms */
function score_letters(text, letter_forms) {
	let score_sum = 0, character_count = 0;
	for (const [, character_before = "", non_ascii_run = "", character_after = ""] of text.matchAll(/([\0-\x7f]?)([^\0-\x7f]+)([\0-\x7f]?)/g)) {
		const characters = [...non_ascii_run], is_beside_ascii_letter = /[A-Za-z]/.test(character_before + character_after);
		let last_case = /[a-z]/.test(character_before) ? "lowercase" : /[A-Z]/.test(character_before) ? "uppercase" : "", run_length = 0;
		for (const character of characters) {
			if (neutral_characters.has(character)) {
				last_case = "";
				run_length = 0;
				continue;
			}
			const form = letter_forms.letter_form_by_letter.get(character);
			character_count++;
			run_length++;
			if (!form) {
				score_sum--;
				last_case = "";
				continue;
			}
			const is_uppercase = form === "uppercase" || form === "frequent_uppercase";
			score_sum += form === "lowercase" || form === "uppercase" || characters.length === 1 && !is_beside_ascii_letter ? 0.4 : 1;
			if (is_uppercase && last_case === "lowercase") score_sum -= 1.5;
			if (letter_forms.is_latin_script ? run_length > 2 : is_beside_ascii_letter) score_sum -= 1.2;
			last_case = is_uppercase ? "uppercase" : "lowercase";
		}
	}
	return character_count > 0 ? score_sum / character_count : undefined;
}

/** @typedef {(first_byte: number, second_byte: number) => boolean} CodeTest */
/** @type {{ multibyte_encoding_id: string, is_frequent_code: CodeTest, is_kana_code: CodeTest }[]} */
const MULTIBYTE_ENCODINGS = [
	{ multibyte_encoding_id: "euc-kr", is_frequent_code: (a, b) => b >= 0xa1 && (a >= 0xb0 && a <= 0xc8 || a === 0xa1 || a === 0xa3), is_kana_code: () => false },
	{ multibyte_encoding_id: "gb18030", is_frequent_code: (a, b) => b >= 0xa1 && (a >= 0xb0 && a <= 0xd7 || a === 0xa1 || a === 0xa3), is_kana_code: () => false },
	{ multibyte_encoding_id: "big5", is_frequent_code: (a) => a >= 0xa4 && a <= 0xc6 || a === 0xa1, is_kana_code: () => false },
	{ multibyte_encoding_id: "shift_jis", is_frequent_code: (a, b) => a >= 0x88 && a <= 0x97 || a === 0x81 || a === 0x82 || a === 0x83 && b <= 0x96, is_kana_code: (a, b) => a === 0x82 && b >= 0x9f || a === 0x83 && b <= 0x96 },
	{ multibyte_encoding_id: "euc-jp", is_frequent_code: (a) => a >= 0xb0 && a <= 0xcf || a === 0xa1 || a >= 0xa3 && a <= 0xa5, is_kana_code: (a) => a === 0xa4 || a === 0xa5 },
];

/** @param {string} sample @param {typeof MULTIBYTE_ENCODINGS[number]} encoding @param {(encoding_id: string, code: number) => boolean} has_character */
function score_multibyte_encoding(sample, encoding, has_character) {
	const { multibyte_encoding_id: encoding_id } = encoding;
	let character_count = 0, frequent_count = 0, kana_count = 0;
	for (const [byte_run] of sample.matchAll(/[\x80-\xff][\x30-\xff]*/g)) {
		let index = 0, consecutive_count = 0, consecutive_frequent_score = 0;
		while (index < byte_run.length) {
			const first_byte = byte_run.charCodeAt(index), second_byte = index + 1 < byte_run.length ? byte_run.charCodeAt(index + 1) : 0;
			if (first_byte < 128) {
				if (consecutive_count > 1) frequent_count += consecutive_frequent_score;
				consecutive_count = consecutive_frequent_score = 0;
				index++;
				continue;
			}
			consecutive_count++;
			character_count++;
			if (encoding_id === "shift_jis" && first_byte >= 0xa1 && first_byte <= 0xdf) {
				consecutive_frequent_score += 0.3;
				index++;
			} else if (encoding_id === "euc-jp" && first_byte === 0x8e && second_byte >= 0xa1 && second_byte <= 0xdf) {
				consecutive_frequent_score += 0.3;
				index += 2;
			} else if (encoding_id === "gb18030" && /^[\x81-\xfe][0-9][\x81-\xfe][0-9]/.test(byte_run.slice(index, index + 4))) index += 4;
			else if (second_byte && has_character(encoding_id, first_byte * 256 + second_byte)) {
				index += 2;
				if (encoding.is_frequent_code(first_byte, second_byte)) consecutive_frequent_score++;
				if (encoding.is_kana_code(first_byte, second_byte)) kana_count++;
			} else return undefined;
		}
		if (consecutive_count > 1) frequent_count += consecutive_frequent_score;
	}
	if (!character_count) return undefined;
	const is_japanese = encoding_id === "shift_jis" || encoding_id === "euc-jp";
	return frequent_count / character_count * (is_japanese && kana_count / character_count < 0.05 ? 0.65 : 1);
}

/** @param {Uint8Array} bytes @param {(bytes: Uint8Array, encoding_id: string) => string} decode */
function detect_utf16_without_mark(bytes, decode) {
	if (!bytes.includes(0)) return undefined;
	const sample = bytes.subarray(0, Math.min(4096, bytes.length - bytes.length % 2));
	return ["utf-16le", "utf-16be"].find((encoding_id) => {
		const text = decode(sample, encoding_id);
		return !/[\0-\x08\x0e-\x1a\x1c-\x1f\x7f]|[\u{10d800}-\u{10dfff}]|[\ufffe\uffff]/u.test(text) && /[ \n]/.test(text);
	});
}

/** @param {string} sample */
function is_mostly_utf8(sample) {
	const remaining_text = sample.replace(/[\xc2-\xdf][\x80-\xbf]/g, "").replace(/[\xe0-\xef][\x80-\xbf]{2}/g, "").replace(/[\xf0-\xf4][\x80-\xbf]{3}/g, "");
	return (sample.match(/[\xc2-\xf4][\x80-\xbf]+/g)?.length ?? 0) > (remaining_text.match(/[\x80-\xff]/g)?.length ?? 0);
}

/**
 * @param {(bytes: Uint8Array, encoding_id: string) => string} decode
 * @param {(encoding_id: string, code: number) => boolean} has_character Returns whether an encoding has a character for a two-byte code.
 * @returns {(bytes: Uint8Array, user_language: string | undefined) => string}
 */
export const create_encoding_guesser = (decode, has_character) => (bytes, user_language) => {
	const utf16_encoding_id = detect_utf16_without_mark(bytes, decode);
	if (utf16_encoding_id) return utf16_encoding_id;
	const sample = extract_non_ascii_lines(bytes), sample_bytes = Uint8Array.from(sample, (character) => character.charCodeAt(0));
	if (is_mostly_utf8(sample)) return "utf-8";
	const language_tag = (user_language ?? "").replaceAll("_", "-"), id_by_language = lists.encoding_id_by_language;
	const usual_encoding_id = id_by_language.get(/^[A-Za-z]+-[A-Za-z]+/.exec(language_tag)?.[0] ?? "")
		?? id_by_language.get(/^[A-Za-z]+/.exec(language_tag)?.[0] ?? "") ?? WESTERN_ENCODING_ID;
	/** @type {string | undefined} */
	let best_encoding_id, best_score = MIN_MULTIBYTE_SCORE;
	for (const encoding of MULTIBYTE_ENCODINGS) {
		let score = score_multibyte_encoding(sample, encoding, has_character);
		if (score === undefined) continue;
		if (encoding.multibyte_encoding_id === usual_encoding_id) score += USER_LANGUAGE_BONUS;
		if (score > best_score) [best_encoding_id, best_score] = [encoding.multibyte_encoding_id, score];
	}
	best_score -= MULTIBYTE_ADVANTAGE;
	/** @type {Map<string, string>} */
	const text_by_encoding_id = new Map();
	for (const letter_forms of get_letter_forms()) for (const encoding_id of letter_forms.candidate_encoding_ids) {
		const text = text_by_encoding_id.get(encoding_id) ?? decode(sample_bytes, encoding_id);
		text_by_encoding_id.set(encoding_id, text);
		let score = score_letters(text, letter_forms) ?? (encoding_id === usual_encoding_id || encoding_id === WESTERN_ENCODING_ID ? NEUTRAL_SCORE : undefined);
		if (score === undefined) continue;
		if (encoding_id === "macintosh") score -= MACINTOSH_PENALTY;
		if (encoding_id === usual_encoding_id) score += USER_LANGUAGE_BONUS;
		if (score > (best_encoding_id ? best_score : 0)) [best_encoding_id, best_score] = [encoding_id, score];
	}
	const is_usually_multibyte = MULTIBYTE_ENCODINGS.some((encoding) => encoding.multibyte_encoding_id === usual_encoding_id);
	return best_encoding_id ?? (is_usually_multibyte ? WESTERN_ENCODING_ID : usual_encoding_id);
};
