// What was seen before, at once, and then what is there now. In a page this stands for lua/web/stale_while_revalidate.lua: the browser's own cache keeps it.
/** @import { Operation } from "../results.js" */

let wants_old = false;

/**
 * Only what the browser has already; "not now" if it hasn't.
 * @template T
 * @param {() => T} call
 * @returns {T}
 */
export function only_old(call) {
	wants_old = true;
	try {
		return call();
	} finally {
		wants_old = false;
	}
}

/** Whether what is asked for now is only wanted from the cache. */
export function is_old_wanted() {
	return wants_old;
}

/**
 * @template {{ discriminator: string }} R
 * @param {(told: (result: R) => void) => Operation} call
 * @param {(result: R, is_old: boolean) => void} told
 * @returns {Operation}
 */
export function both(call, told) {
	let is_told = false;
	only_old(() => call((result) => {
		if (!is_told && result.discriminator === "done") told(result, true);
	}));
	return call((result) => {
		is_told = true;
		told(result, false);
	});
}
