// What is different between two texts, by lines, as lua/text/difference.lua says it for windows. E. W. Myers, An O(ND) difference algorithm and its variations, 1986.

/** Lines, counted from 0 and before `to`. One of the two ranges can be empty. @typedef {{ from_before: number, to_before: number, from_after: number, to_after: number }} Region */
/** @typedef {{ before: string[], after: string[], regions: Region[] }} Difference */

/** If more lines than this differ, all of them count as one change, so time never grows with the square of the text. */
const MOST = 1024;

/**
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
 * @param {number} from the same in both
 * @param {number} a_end
 * @param {number} b_end
 */
function between(before, after, from, a_end, b_end) {
	const a = a_end - from, b = b_end - from, whole = [{ from_before: from, to_before: a_end, from_after: from, to_after: b_end }];
	/** How far each diagonal got, after each number of changes. @type {Int32Array[]} */
	const steps = [];
	let last = new Int32Array(3);
	for (let d = 0; d <= Math.min(a + b, MOST); d++) {
		// Diagonal k is at k + d + 1 here, and at k + d in the one before.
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
 * Whether diagonal k is reached after d changes by adding a line, and not by removing one.
 * @param {Int32Array} last after d - 1 changes, in which k is at k + d
 * @param {number} k
 * @param {number} d
 */
const came_down = (last, k, d) => k === -d || k !== d && (last[k + d - 1] ?? 0) < (last[k + d + 1] ?? 0);

/**
 * @param {Int32Array[]} steps
 * @param {number} x
 * @param {number} y
 * @param {number} from
 * @param {number} count of changes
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
