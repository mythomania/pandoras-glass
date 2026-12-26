// What belongs to a thing, without keeping the thing. In a page this stands for lua/web/weak.lua.
/**
 * @template {object} K
 * @template V
 * @typedef {{ get: (key: K) => V | undefined, set: (key: K, value: V) => void }} Weak
 */

/**
 * @template {object} K
 * @template V
 * @returns {Weak<K, V>}
 */
export function create() {
	/** @type {WeakMap<K, V>} */
	const all = new WeakMap();
	return { get: (key) => all.get(key), set: (key, value) => void all.set(key, value) };
}
