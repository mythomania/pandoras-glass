// JSON as lua/web/json.lua has it, by the browser's own reader and writer. In a page this stands for that module.
/** @typedef {{ discriminator: "null" }} Null */
/** @typedef {{ discriminator: "list", items: Json[] }} JsonArray */
/** @typedef {{ discriminator: "object", fields: Map<string, Json>, field_order?: string[] }} JsonObject */
// Written out: in a JSDoc type, TypeScript reads `Null` and `Object` alone as its own.
/** @typedef {{ discriminator: "null" } | { discriminator: "list", items: Json[] } | { discriminator: "object", fields: Map<string, Json>, field_order?: string[] }} JsonTableValue */
/** @typedef {string | number | boolean | JsonTableValue} Json */

/** How deep a value may be, as in the Lua module. */
const MAX_DEPTH = 32;

/**
 * What JSON.parse gave, or an answer's json(). Nothing if it is deeper than `max_depth`.
 * @param {unknown} value
 * @param {number} [max_depth]
 * @param {() => void} [on_nested_value] called between values
 * @returns {Json | undefined}
 */
function convert_js_value(value, max_depth = MAX_DEPTH, on_nested_value = undefined) {
	on_nested_value?.();
	if (typeof value === "string" || typeof value === "number" || typeof value === "boolean") return value;
	if (typeof value !== "object" || value === null) return { discriminator: "null" };
	if (max_depth <= 0) return undefined;
	if (Array.isArray(value)) {
		/** @type {Json[]} */
		const items = [];
		for (const one of value) {
			const item = convert_js_value(one, max_depth - 1, on_nested_value);
			if (item === undefined) return undefined;
			items.push(item);
		}
		return { discriminator: "list", items };
	}
	/** @type {Map<string, Json>} */
	const fields = new Map();
	for (const [name, one] of Object.entries(value)) {
		const field = convert_js_value(one, max_depth - 1, on_nested_value);
		if (field === undefined) return undefined;
		fields.set(name, field);
	}
	return { discriminator: "object", fields };
}

/**
 * What JSON.parse gave, or an answer's json(), however deep it is.
 * @param {unknown} value
 * @returns {Json}
 */
export function json_value_from_js_value(value) {
	return convert_js_value(value, Infinity) ?? { discriminator: "null" };
}

/**
 * @param {string} text
 * @param {number} [max_depth] how deep it may be instead of MAX_DEPTH
 * @param {() => void} [on_nested_value] called between values
 * @returns {[Json | undefined, string | undefined]}
 */
export function parse(text, max_depth, on_nested_value) {
	try {
		const value = convert_js_value(JSON.parse(text), max_depth ?? MAX_DEPTH, on_nested_value);
		return value === undefined ? [undefined, "too deep"] : [value, undefined];
	} catch (error) {
		return [undefined, String(error)];
	}
}
/** A text with halves of pairs, which stand for the bytes of a name that isn't UTF-8, is read like any other. @param {string} text */
export const parse_surrogateescape = (text) => parse(text, undefined, undefined);

/**
 * Also halves of pairs.
 * @param {string} text
 */
export function serialize_surrogateescape_text(text) {
	return JSON.stringify(text);
}
export const serialize_text = serialize_surrogateescape_text;

/** @param {number} number */
export function serialize_number(number) {
	if (!Number.isFinite(number)) throw new Error("a number that JSON doesn't have");
	return JSON.stringify(number);
}

/**
 * @param {Json} value
 * @returns {string}
 */
export function serialize(value) {
	if (typeof value === "number") return serialize_number(value);
	if (typeof value !== "object") return JSON.stringify(value);
	if (value.discriminator === "null") return "null";
	if (value.discriminator === "list") return `[${value.items.map(serialize).join(",")}]`;
	const names = [...value.fields.keys()].sort();
	return `{${names.map((name) => `${serialize_surrogateescape_text(name)}:${serialize(value.fields.get(name) ?? { discriminator: "null" })}`).join(",")}}`;
}
export const serialize_surrogateescape = serialize;

/** @param {string} text */
export function is_utf8(text) {
	return text.isWellFormed();
}
