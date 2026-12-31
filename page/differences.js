// Compares two texts by lines, as lua/text/difference.lua does in windows. Algorithm: E. W. Myers, "An O(ND) Difference Algorithm and Its
// Variations", 1986.

/**
 * A changed range of lines, counted from 0; the end isn't included. One of the two ranges can be empty.
 * @typedef {{ from_before: number, to_before: number, from_after: number, to_after: number }} Region
 */
/** @typedef {{ before: string[], after: string[], regions: Region[] }} Difference */

/**
 * With more removed and added lines than this, everything between the common start and end is one region. This keeps the time from growing
 * with the square of the text's length.
 */
const MOST = 1024;

/**
 * Returns the lines of both texts and the regions that differ, in order.
 * @param {string} one
 * @param {string} other
 * @returns {Difference}
 */
export function difference(one, other) {
	const before = one.split("\n"), after = other.split("\n");
	let from = 0, a_end = before.length, b_end = after.length;
	while (from < a_end && from < b_end && before[from] === after[from]) from++;
	while (a_end > from && b_end > from && before[a_end - 1] === after[b_end - 1]) a_end--, b_end--;
	return { before, after, regions: from === a_end && from === b_end ? [] : between(before, after, from, a_end, b_end) };
}

/**
 * @param {string[]} before
 * @param {string[]} after
 * @param {number} from The first line that differs, in both texts.
 * @param {number} a_end
 * @param {number} b_end
 */
function between(before, after, from, a_end, b_end) {
	const a = a_end - from, b = b_end - from, whole = [{ from_before: from, to_before: a_end, from_after: from, to_after: b_end }];
	/** For each number of changes d, the furthest line of `before` on each diagonal k. @type {Int32Array[]} */
	const steps = [];
	let last = new Int32Array(3);
	for (let d = 0; d <= Math.min(a + b, MOST); d++) {
		// The index of diagonal k is k + d + 1 in this array and k + d in the previous one.
		const now = new Int32Array(2 * d + 3);
		let is_done = false;
		for (let k = -d; k <= d && !is_done; k += 2) {
			let x = d === 0 ? 0 : came_down(last, k, d) ? last[k + d + 1] ?? 0 : (last[k + d - 1] ?? 0) + 1, y = x - k;
			while (x < a && y < b && before[from + x] === after[from + y]) x++, y++;
			now[k + d + 1] = x;
			is_done = x >= a && y >= b;
		}
		if (is_done) return back(steps, a, b, from, d);
		steps.push(now);
		last = now;
	}
	return whole;
}

/**
 * Returns whether the path to diagonal k after d changes ends with an added line, rather than a removed one.
 * @param {Int32Array} last The array for d - 1 changes.
 * @param {number} k
 * @param {number} d
 */
const came_down = (last, k, d) => k === -d || k !== d && (last[k + d - 1] ?? 0) < (last[k + d + 1] ?? 0);

/**
 * Follows the path back from the end and joins adjacent changes to regions.
 * @param {Int32Array[]} steps
 * @param {number} x
 * @param {number} y
 * @param {number} from
 * @param {number} count Number of changes.
 */
function back(steps, x, y, from, count) {
	/** @type {Region[]} */
	const out = [];
	for (let d = count; d > 0; d--) {
		const last = steps[d - 1] ?? new Int32Array(3), k = x - y, is_added = came_down(last, k, d);
		const next = is_added ? k + 1 : k - 1, a = last[next + d] ?? 0, b = a - next, first = out[0];
		const one = { from_before: from + a, to_before: from + a + (is_added ? 0 : 1), from_after: from + b, to_after: from + b + (is_added ? 1 : 0) };
		if (first && first.from_before === one.to_before && first.from_after === one.to_after) {
			first.from_before = one.from_before;
			first.from_after = one.from_after;
		} else out.unshift(one);
		x = a;
		y = b;
	}
	return out;
}
