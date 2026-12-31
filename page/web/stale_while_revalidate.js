// What was seen before, at once, and then what is there now. In a page this stands for lua/web/stale_while_revalidate.lua: the browser's own cache keeps it.
/** @import { Operation } from "../results.js" */

let is_cached_only = false;

/**
 * Only what the browser has already; "not now" if it hasn't.
 * @template T
 * @param {() => T} call
 * @returns {T}
 */
export function request_cached_only(call) {
	is_cached_only = true;
	try {
		return call();
	} finally {
		is_cached_only = false;
	}
}

/** Whether what is asked for now is only wanted from the cache. */
export function is_cached_only_requested() {
	return is_cached_only;
}

/**
 * @template {{ discriminator: string }} R
 * @param {(callback: (result: R) => void) => Operation} start_request
 * @param {(result: R, is_cached: boolean) => void} callback
 * @returns {Operation}
 */
export function request_cached_then_current(start_request, callback) {
	let has_current_result = false;
	request_cached_only(() => start_request((result) => {
		if (!has_current_result && result.discriminator === "done") callback(result, true);
	}));
	return start_request((result) => {
		has_current_result = true;
		callback(result, false);
	});
}
