// What page/handed.js reads and writes the values of the line with. What comes is checked like anything from outside, as a
// mistake in it means that page and program don't belong together. What goes is what JSON has.
/** @typedef {string | number | boolean | null | undefined | Json[] | { [name: string]: Json }} Json */

/** @returns {never} */
export function wrong() {
	throw new Error("something else came over the line than was expected");
}

/** @param {unknown} v */
export function text(v) {
	return typeof v === "string" && v.isWellFormed() ? v : wrong();
}

/** @param {unknown} v */
export function number(v) {
	return typeof v === "number" && Number.isFinite(v) ? v : wrong();
}

/** @param {unknown} v */
export function boolean(v) {
	return typeof v === "boolean" ? v : wrong();
}

/**
 * @param {unknown} v
 * @returns {unknown[]}
 */
export function items(v) {
	return Array.isArray(v) ? v : wrong();
}

/**
 * @param {unknown} v
 * @returns {[unknown, unknown]}
 */
export function pair(v) {
	const both = items(v);
	return both.length === 2 ? [both[0], both[1]] : wrong();
}

/**
 * @param {unknown} v
 * @returns {v is Record<string, unknown>}
 */
function is_record(v) {
	return typeof v === "object" && v !== null && !Array.isArray(v);
}

/**
 * A record that has no other fields than these.
 * @param {unknown} v
 * @param {string[]} names
 */
export function fields(v, names) {
	return is_record(v) && Object.keys(v).every((name) => names.includes(name)) ? v : wrong();
}

/**
 * The field that tells which of several records it is.
 * @param {unknown} v
 * @param {string} name
 */
export function tag(v, name) {
	return is_record(v) ? v[name] : wrong();
}
