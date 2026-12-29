// What Lua has and JavaScript hasn't, for the output of lua/annotated_lua/javascript.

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
 * The value if it's an instance of this class.
 * @template T
 * @param {unknown} value
 * @param {new (...args: any) => T} Class
 * @returns {T | undefined}
 */
export const instance = (value, Class) => value instanceof Class ? value : undefined;

/**
 * One element of a typed array.
 * @param {{ [index: number]: number }} array
 * @param {number} index from 0
 * @param {number} value
 */
export function put(array, index, value) {
	array[index] = value;
}

/**
 * What `..` and tostring make of it. LuaJIT writes a number with 14 digits, and rounds a half to the even digit.
 * @param {string | number | boolean | undefined} value
 */
export function text(value) {
	if (value === undefined) return "nil";
	if (typeof value !== "number") return String(value);
	if (value !== value) return "nan";
	if (value === 0) return Object.is(value, 0) ? "0" : "-0";
	if (Math.abs(value) === Infinity) return value > 0 ? "inf" : "-inf";
	if (Number.isInteger(value) && Math.abs(value) < 1e14) return String(value);
	// No number is so close to a half without being one that 100 digits don't show it.
	const half = /^(-?\d\.\d{12}[02468])50*(e.*)$/.exec(value.toExponential(99));
	const rounded = half ? `${half[1]}${half[2]}` : value.toExponential(13);
	const at = rounded.indexOf("e"), power = Number(rounded.slice(at + 1));
	if (power >= -4 && power < 14) return without_zeros(Number(rounded).toFixed(13 - power));
	return `${without_zeros(rounded.slice(0, at))}e${power < 0 ? "-" : "+"}${String(Math.abs(power)).padStart(2, "0")}`;
}
/** @param {string} digits */
function without_zeros(digits) {
	return digits.includes(".") ? digits.replace(/\.?0+$/, "") : digits;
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
