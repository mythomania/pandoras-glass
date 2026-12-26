// What is copied from a page. In a page this replaces lua/everything/handed.lua: the files are on another computer, so other programs get no paths, but the names, and what they can download when it's dragged to them.
import * as json from "../web/json.js";
import * as selections from "../window/selections.js";
/** @import { Thing } from "./thing.js" */
/** @import { Offered } from "../window/selections.js" */

export const OWN = "application/x-everything-things";
/** A type of Chromium's, for one file. */
export const DOWNLOAD = "DownloadURL";

/**
 * @param {Thing[]} things
 * @param {string} verb
 * @param {string} [download] of downloading.js
 * @returns {Offered}
 */
export function offer(things, verb, download) {
	const names = selections.text(things.map(({ name }) => name).join("\n"));
	const own = json.write_any({ is: "object", fields: new Map(Object.entries({ verb, at: { is: "list", items: things.map(({ seen }) => seen) } })) });
	return { types: [OWN, ...download === undefined ? [] : [DOWNLOAD], ...names.types], write: (type, give) => type === OWN ? give(own) : type === DOWNLOAD ? give(download) : names.write(type, give) };
}

/**
 * @param {Offered} offered
 * @param {unknown} _given
 * @param {unknown} _address
 */
export const instead = (offered, _given, _address) => offered;

/**
 * @param {string} text
 * @returns {[string | undefined, string[]]}
 */
export function read(text) {
	const [value] = json.read(text);
	if (typeof value !== "object" || value.is !== "object") return [undefined, []];
	const verb = value.fields.get("verb"), at = value.fields.get("at");
	return [typeof verb === "string" ? verb : undefined, typeof at === "object" && at.is === "list" ? at.items.filter((one) => typeof one === "string") : []];
}
