// In a page this replaces lua/window/latin1.lua. The browser gives and takes text as text, so there is nothing to convert.

/** @param {string} text */
export const to_utf8 = (text) => text;
/** @param {string} text */
export const from_utf8 = (text) => text;
