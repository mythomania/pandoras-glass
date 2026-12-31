// Returns a random ID of 80 bits, as 20 hexadecimal digits. In a page, this replaces lua/boards/random_ids.lua.
/** @param {(count: number) => string} _random Unused, because the browser has its own random number generator. */
export default (_random) => Array.from(crypto.getRandomValues(new Uint8Array(10)), (byte) => byte.toString(16).padStart(2, "0")).join("");
