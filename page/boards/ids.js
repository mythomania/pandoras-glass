// An id that nobody else has. There this replaces lua/boards/ids.lua.
export default () => Array.from(crypto.getRandomValues(new Uint8Array(10)), (byte) => byte.toString(16).padStart(2, "0")).join("");
