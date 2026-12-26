// Reading what came as JSON: each gives an error if it isn't what it says. In a page this stands for lua/web/values.lua.

/**
 * @param {string} what
 * @returns {never}
 */
export function wrong(what) {
	throw new Error(`not what was expected: ${what}`);
}

/** @param {unknown} value */
export function text(value) {
	return typeof value === "string" ? value : wrong("a text");
}

/** @param {unknown} value */
export function number(value) {
	return typeof value === "number" ? value : wrong("a number");
}

/** @param {unknown} value */
export function boolean(value) {
	return typeof value === "boolean" ? value : wrong("true or false");
}

/** @param {unknown} value */
export function is_nil(value) {
	return value === undefined || value === null;
}

/**
 * @param {unknown} value
 * @returns {unknown[]}
 */
export function items(value) {
	return Array.isArray(value) ? value : wrong("a list");
}

/**
 * @param {unknown} value
 * @returns {Map<string, unknown>}
 */
export function fields(value) {
	return typeof value === "object" && value !== null && !Array.isArray(value) ? new Map(Object.entries(value)) : wrong("a record");
}
