// Requests data and shows the result from the browser's cache until the current one arrives. In a page, this replaces
// lua/web/stale_while_revalidate.lua.
/** @import { Operation } from "../results.js" */

let is_cached_only = false;

/**
 * Calls a function whose requests are only answered from the browser's cache. Their result is "not now" if it isn't cached.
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

/** Returns whether requests that start now may only be answered from the browser's cache. */
export function is_cached_only_requested() {
	return is_cached_only;
}

/**
 * Starts a request that only reads, once from the cache and once normally. A cached result is only passed on if it is a success and
 * the current one hasn't arrived. Returns the operation of the current request.
 * @template {{ discriminator: string }} R
 * @param {(callback: (result: R) => void) => Operation} start_request
 * @param {(result: R, is_cached: boolean) => void} callback `is_cached`: The result may be outdated.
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
