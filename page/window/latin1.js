// Replaces lua/window/latin1.lua in a page. Texts are JavaScript strings there, not bytes, so nothing has to be converted.

/** @param {string} text */
export const to_utf8 = (text) => text;
/** @param {string} text */
export const from_utf8 = (text) => text;
