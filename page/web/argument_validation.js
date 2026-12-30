// Reading what came as JSON: each gives an error if it isn't what it says. In a page this stands for lua/web/argument_validation.lua.
/** @import { Json } from "./json.js" */

/**
 * @param {string} what
 * @returns {never}
 */
export function wrong(what) {
	throw new Error(`not what was expected: ${what}`);
}

/** @param {Json | undefined} value */
export function text(value) {
	return typeof value === "string" ? value : wrong("a text");
}

/** @param {Json | undefined} value */
export function number(value) {
	return typeof value === "number" ? value : wrong("a number");
}

/** @param {Json | undefined} value */
export function boolean(value) {
	return typeof value === "boolean" ? value : wrong("true or false");
}

/** @param {Json | undefined} value */
export function is_nil(value) {
	return value === undefined || typeof value === "object" && value.discriminator === "null";
}

/** @param {Json | undefined} value */
export function is_list(value) {
	return typeof value === "object" && value.discriminator === "list";
}

/** @param {Json | undefined} value */
export function items(value) {
	return typeof value === "object" && value.discriminator === "list" ? value.items : wrong("a list");
}

/** @param {Json | undefined} value */
export function fields(value) {
	return typeof value === "object" && value.discriminator === "object" ? value.fields : wrong("a record");
}
