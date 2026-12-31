// Checks the types of parsed JSON. The expect_ functions raise an error if the value isn't as expected. In a page, this replaces
// lua/web/json_validation.lua.
/** @import { Json } from "./json.js" */

/**
 * @param {string} expected_description
 * @returns {never}
 */
export function reject(expected_description) {
	throw new Error(`not what was expected: ${expected_description}`);
}

/** @param {Json | undefined} value */
export function expect_text(value) {
	return typeof value === "string" ? value : reject("a text");
}

/** @param {Json | undefined} value */
export function expect_number(value) {
	return typeof value === "number" ? value : reject("a number");
}

/** @param {Json | undefined} value */
export function expect_boolean(value) {
	return typeof value === "boolean" ? value : reject("true or false");
}

/** @param {Json | undefined} value */
export function is_null_or_missing(value) {
	return value === undefined || typeof value === "object" && value.discriminator === "null";
}

/** @param {Json | undefined} value */
export function is_list(value) {
	return typeof value === "object" && value.discriminator === "list";
}

/** @param {Json | undefined} value */
export function expect_items(value) {
	return typeof value === "object" && value.discriminator === "list" ? value.items : reject("a list");
}

/** @param {Json | undefined} value */
export function expect_fields(value) {
	return typeof value === "object" && value.discriminator === "object" ? value.fields : reject("a record");
}
