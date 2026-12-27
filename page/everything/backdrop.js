// What is behind a translucent element of the page, changed as the settings say (docs/backdrop.md).
import * as effects from "../backdrop/effects.js";
/** @import { Effect } from "../backdrop/kind.js" */

/** Of a tile of noise, device pixels. */
const SIDE = 128;

/** By amount, as the value of a CSS property. @type {Map<number, Promise<string>>} */
const tiles = new Map();

/**
 * Black and white with the opacity that changes a medium gray by up to half the amount, as the noise of draw.filter does.
 * @param {number} amount
 * @returns {Promise<string>}
 */
function drawn(amount) {
	const canvas = document.createElement("canvas");
	canvas.width = canvas.height = SIDE;
	const on = canvas.getContext("2d");
	if (!on) return Promise.resolve("none");
	const image = on.createImageData(SIDE, SIDE), { data } = image;
	for (let at = 0; at < data.length; at += 4) {
		const by = (Math.random() - 0.5) * amount;
		data.fill(by > 0 ? 255 : 0, at, at + 3);
		// Rounded up or down at random, since small amounts are less than one step.
		data[at + 3] = Math.floor(Math.min(1, 2 * Math.abs(by)) * 255 + Math.random());
	}
	on.putImageData(image, 0, 0);
	return new Promise((resolve) => canvas.toBlob((blob) => resolve(blob ? `url(${URL.createObjectURL(blob)})` : "none")));
}

/**
 * Sets the properties --NAME, for backdrop-filter, and --NAME-noise, for background-image, with --noise-size for its size.
 * @param {CSSStyleDeclaration} style
 * @param {string} name
 * @param {Effect[]} list
 * @param {number} opacity of a color that lies below the noise instead of above it; 0: there is none
 */
export function put(style, name, list, opacity) {
	style.setProperty(`--${name}`, effects.css(list));
	const amount = Math.round(effects.noise(list) * (1 - opacity) * 1000) / 1000, property = `--${name}-noise`;
	if (amount === 0) return void style.setProperty(property, "none");
	const tile = tiles.get(amount) ?? drawn(amount);
	tiles.set(amount, tile);
	style.setProperty("--noise-size", `${SIDE / devicePixelRatio}px`);
	// Something else may have been set in the meantime.
	style.setProperty(property, `/* ${amount} */ none`);
	const waits = style.getPropertyValue(property);
	tile.then((url) => { if (style.getPropertyValue(property) === waits) style.setProperty(property, url); });
}
