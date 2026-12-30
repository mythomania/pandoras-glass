// An id that nobody else has. There this replaces lua/boards/random_ids.lua.
/** @param {(count: number) => string} _random the browser has its own */
export default (_random) => Array.from(crypto.getRandomValues(new Uint8Array(10)), (byte) => byte.toString(16).padStart(2, "0")).join("");
