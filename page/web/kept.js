// What was seen before, at once, and then what is there now. In a page this stands for lua/web/kept.lua: the browser's own cache keeps it.
/** @import { Running } from "../results.js" */

let wants_old = false;

/** Whether what is asked for now is only wanted from the cache. */
export function is_old_wanted() {
	return wants_old;
}

/**
 * @template R
 * @param {(told: (result: R) => void) => Running} call
 * @param {(result: R, is_old: boolean) => void} told
 * @returns {Running}
 */
export function both(call, told) {
	let is_told = false;
	wants_old = true;
	try {
		call((result) => {
			if (!is_told) told(result, true);
		});
	} finally {
		wants_old = false;
	}
	return call((result) => {
		is_told = true;
		told(result, false);
	});
}
