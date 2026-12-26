// JSON as lua/web/json.lua has it, by the browser's own reader and writer. In a page this stands for that module.
/** @typedef {string | number | boolean | { is: "null" } | { is: "list", items: Json[] } | { is: "object", fields: Map<string, Json> }} Json */

/**
 * What JSON.parse gave, or an answer's json().
 * @param {unknown} value
 * @returns {Json}
 */
export function of(value) {
	if (typeof value === "string" || typeof value === "number" || typeof value === "boolean") return value;
	if (Array.isArray(value)) return { is: "list", items: value.map(of) };
	if (typeof value === "object" && value !== null) return { is: "object", fields: new Map(Object.entries(value).map(([name, one]) => [name, of(one)])) };
	return { is: "null" };
}

/**
 * @param {string} text
 * @returns {[Json | undefined, string | undefined]}
 */
export function read(text) {
	try {
		return [of(JSON.parse(text)), undefined];
	} catch (error) {
		return [undefined, String(error)];
	}
}
/** A text with halves of pairs, which stand for the bytes of a name that isn't UTF-8, is read like any other. */
export const read_any = read;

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
	if (value.is === "null") return "null";
	if (value.is === "list") return `[${value.items.map(write).join(",")}]`;
	const names = [...value.fields.keys()].sort();
	return `{${names.map((name) => `${any_text(name)}:${write(value.fields.get(name) ?? { is: "null" })}`).join(",")}}`;
}
export const write_any = write;

/** @param {string} text */
export function is_utf8(text) {
	return text.isWellFormed();
}
