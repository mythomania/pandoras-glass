// What Lua has and JavaScript hasn't, for the output of check/javascript.

/**
 * Runs f. Gives its result, or undefined and why it failed.
 * @template T
 * @param {() => T} f
 * @returns {[T | undefined, string | undefined]}
 */
export function attempt(f) {
	try {
		return [f(), undefined];
	} catch (error) {
		return [undefined, error instanceof Error ? error.message : String(error)];
	}
}

/**
 * `throw` where a value is wanted.
 * @param {string} why
 * @returns {never}
 */
export function fail(why) {
	throw new Error(why);
}

/**
 * The remainder with the sign of b, where % has that of a. Computed as LuaJIT does it, so that it's off by the same.
 * @param {number} a
 * @param {number} b
 */
export function mod(a, b) {
	return a - Math.floor(a / b) * b;
}

/**
 * For sort, from a function that tells whether a comes before b.
 * @template T
 * @param {(a: T, b: T) => boolean} before
 * @returns {(a: T, b: T) => number}
 */
export function by(before) {
	return (a, b) => (before(a, b) ? -1 : before(b, a) ? 1 : 0);
}

/**
 * The order of code points, which is that of the bytes in UTF-8. `<` has that of UTF-16, which puts U+1F600 before U+FF01.
 * @param {string} a
 * @param {string} b
 */
export function compare(a, b) {
	const length = Math.min(a.length, b.length);
	for (let i = 0; i < length; i++) {
		const x = a.charCodeAt(i), y = b.charCodeAt(i);
		if (x !== y) {
			const is_half = x >= 0xd800 && x < 0xe000;
			return is_half === (y >= 0xd800 && y < 0xe000) ? x - y : is_half ? 1 : -1;
		}
	}
	return a.length - b.length;
}

/**
 * Takes the item out of the list and gives it, or undefined if there is none at that index.
 * @template T
 * @param {T[]} list
 * @param {number} index
 */
export function take_out(list, index) {
	return index < 0 ? undefined : list.splice(index, 1)[0];
}
