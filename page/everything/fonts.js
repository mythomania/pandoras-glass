/**
 * The fonts of the settings, as far as a browser can use them (docs/fonts.md): by name, if they're installed on the device that shows the page.
 * @import { Choice } from "../text/font_choice.js"
 */

// These aren't names of fonts, so they aren't quoted.
const GENERIC = new Set(["sans-serif", "serif", "monospace", "system-ui", "cursive", "fantasy", "math", "emoji"]);

/** @param {Choice | undefined} choice @param {string} usual */
function families(choice, usual) {
	const names = [choice?.family, ...choice?.fallback ?? []].filter((name) => name !== undefined && !/^~?\//.test(name));
	return names.length > 0 ? `${names.map((name) => GENERIC.has(name) ? name : JSON.stringify(name)).join(", ")}, ${usual}` : "";
}

/** @param {Map<string, number> | undefined} all */
const tagged = (all) => [...all ?? []].map(([tag, value]) => `${JSON.stringify(tag)} ${value}`).join(", ");

/**
 * Sets them for all that is in an element. The rules of ui.styles read the variables.
 * @param {CSSStyleDeclaration} style
 * @param {{ font: Choice | undefined, code_font: Choice | undefined }} seen
 */
export function put_fonts(style, { font, code_font }) {
	const size = font?.size ?? 1, code_size = code_font?.size ?? 1;
	style.fontFamily = families(font, "system-ui, sans-serif");
	style.fontWeight = `${font?.weight ?? ""}`;
	style.fontFeatureSettings = tagged(font?.features);
	style.fontVariationSettings = tagged(font?.axes);
	style.fontSize = size === 1 ? "" : `${size}rem`;
	for (const [name, value] of Object.entries({
		"--font-size": size === 1 ? "" : `${size}`, "--code-size": code_size === 1 ? "" : `${code_size}`, "--code-ratio": code_size === size ? "" : `${code_size / size}`,
		"--code-font": families(code_font, "ui-monospace, monospace"), "--code-weight": `${code_font?.weight ?? 400}`,
		"--code-features": tagged(code_font?.features) || "normal", "--code-axes": tagged(code_font?.axes) || "normal",
	})) if (value) style.setProperty(name, value); else style.removeProperty(name);
}
