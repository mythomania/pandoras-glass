// What is copied from a page. In a page this replaces lua/everything/handed.lua: the files are on another computer, so other programs get no paths, but the names.
import * as selections from "../window/selections.js";
/** @import { Thing } from "./thing.js" */
/** @import { Offered } from "../window/selections.js" */

export const OWN = "application/x-everything-things";

/** @param {Thing[]} things */
export const offer = (things) => selections.text(things.map(({ name }) => name).join("\n"));

/**
 * @param {Offered} offered
 * @param {unknown} _given
 * @param {unknown} _address
 */
export const instead = (offered, _given, _address) => offered;
