// What belongs to a thing, without keeping the thing. In a page this stands for lua/web/weak_map.lua.
/**
 * @template {object} K
 * @template V
 * @typedef {{ get: (key: K) => V | undefined, set: (key: K, value: V) => void }} WeakTable
 */

/**
 * @template {object} K
 * @template V
 * @returns {WeakTable<K, V>}
 */
export function create() {
	/** @type {WeakMap<K, V>} */
	const all = new WeakMap();
	return { get: (key) => all.get(key), set: (key, value) => void all.set(key, value) };
}
