// JSON as lua/web/json.lua has it, by the browser's own reader and writer. In a page this stands for that module.
/** @typedef {{ discriminator: "null" }} Null */
/** @typedef {{ discriminator: "list", items: Json[] }} Items */
/** @typedef {{ discriminator: "object", fields: Map<string, Json>, order?: string[] }} Object */
// Written out: in a JSDoc type, TypeScript reads `Null` and `Object` alone as its own.
/** @typedef {{ discriminator: "null" } | { discriminator: "list", items: Json[] } | { discriminator: "object", fields: Map<string, Json>, order?: string[] }} Table */
/** @typedef {string | number | boolean | Table} Json */

/** How deep a value may be, as in the Lua module. */
const DEEPEST = 32;

/**
 * What JSON.parse gave, or an answer's json(). Nothing if it is deeper than `deepest`.
 * @param {unknown} value
 * @param {number} [deepest]
 * @param {() => void} [pause] called between values
 * @returns {Json | undefined}
 */
function within(value, deepest = DEEPEST, pause = undefined) {
	pause?.();
	if (typeof value === "string" || typeof value === "number" || typeof value === "boolean") return value;
	if (typeof value !== "object" || value === null) return { discriminator: "null" };
	if (deepest <= 0) return undefined;
	if (Array.isArray(value)) {
		/** @type {Json[]} */
		const items = [];
		for (const one of value) {
			const item = within(one, deepest - 1, pause);
			if (item === undefined) return undefined;
			items.push(item);
		}
		return { discriminator: "list", items };
	}
	/** @type {Map<string, Json>} */
	const fields = new Map();
	for (const [name, one] of Object.entries(value)) {
		const field = within(one, deepest - 1, pause);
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
export function of(value) {
	return within(value, Infinity) ?? { discriminator: "null" };
}

/**
 * @param {string} text
 * @param {number} [deepest] how deep it may be instead of DEEPEST
 * @param {() => void} [pause] called between values
 * @returns {[Json | undefined, string | undefined]}
 */
export function read(text, deepest, pause) {
	try {
		const value = within(JSON.parse(text), deepest ?? DEEPEST, pause);
		return value === undefined ? [undefined, "too deep"] : [value, undefined];
	} catch (error) {
		return [undefined, String(error)];
	}
}
/** A text with halves of pairs, which stand for the bytes of a name that isn't UTF-8, is read like any other. @param {string} text */
export const read_any = (text) => read(text, undefined, undefined);

/**
 * Also halves of pairs.
 * @param {string} text
 */
export function any_text(text) {
	return JSON.stringify(text);
}
export const text = any_text;

/** @param {number} n */
export function number(n) {
	if (!Number.isFinite(n)) throw new Error("a number that JSON doesn't have");
	return JSON.stringify(n);
}

/**
 * @param {Json} value
 * @returns {string}
 */
export function write(value) {
	if (typeof value === "number") return number(value);
	if (typeof value !== "object") return JSON.stringify(value);
	if (value.discriminator === "null") return "null";
	if (value.discriminator === "list") return `[${value.items.map(write).join(",")}]`;
	const names = [...value.fields.keys()].sort();
	return `{${names.map((name) => `${any_text(name)}:${write(value.fields.get(name) ?? { discriminator: "null" })}`).join(",")}}`;
}
export const write_any = write;

/** @param {string} text */
export function is_utf8(text) {
	return text.isWellFormed();
}
