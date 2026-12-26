// Shows the shapes of a drawing (drawings/drawing.js) in a page. There this replaces lua/drawings/drawn.lua: the letters of a text are the browser's, and the list makes elements of an SVG (over.js).
// Pixels are only made on the computer (lua/everything/editing_pictures.lua).
import * as drawings from "./drawing.js";
/** @import { Shape } from "./drawing.js" */
/** @import { Over } from "./over.js" */

/** @type {CanvasRenderingContext2D | null | undefined} */
let measuring;

/** The font that texts of a drawing have, which is that of the interface. */
export function family() {
	return getComputedStyle(document.querySelector(".desk > article") ?? document.body).fontFamily;
}

/** @param {string} text @param {number} size */
export function lay_out(text, size) {
	measuring ??= document.createElement("canvas").getContext("2d");
	const lines = text.split("\n");
	if (!measuring) return { lines, size, width: 0, ascent: size, high: size };
	// Measured large, as some browsers round what is small.
	measuring.font = `100px ${family()}`;
	const by = size / 100, { fontBoundingBoxAscent: up, fontBoundingBoxDescent: down } = measuring.measureText("x");
	return { lines, size, width: Math.max(...lines.map((line) => measuring?.measureText(line).width ?? 0)) * by, ascent: up * by, high: (up + down) * by };
}

/**
 * @param {Over} list
 * @param {Shape[]} shapes
 * @param {number} x @param {number} y the point of the drawing that lies at 0, 0
 * @param {number} scale logical pixels per unit
 */
export function onto(list, shapes, x, y, scale) {
	for (const one of shapes) {
		if (one.is === "text") {
			const [at] = one.points;
			if (at && one.text !== "") list.text(lay_out(one.text, one.size * drawings.LETTERS * scale), (at.x - x) * scale, (at.y - y) * scale, one.stroke);
		} else if (one.is === "rectangle" || one.is === "ellipse") {
			const [left, top, w, h] = drawings.corners(one), across = w * scale / 2, down = h * scale / 2;
			const box = { x: (left - x) * scale, y: (top - y) * scale, w: w * scale, h: h * scale, corners: one.is === "ellipse" ? [across, down, across, down, across, down, across, down] : undefined };
			if (one.fill >= 2 ** 24) list.shape(box, one.fill);
			if (one.size > 0) list.shape({ ...box, border: one.size * scale }, one.stroke);
		} else list.stroke(drawings.flat(one).map((at, i) => (at - (i % 2 === 0 ? x : y)) * scale), one.size * scale, one.stroke);
	}
}

/** @returns {(text: string, size: number) => [number, number]} */
export const measure = () => (text, size) => {
	const { width, high, lines } = lay_out(text, size);
	return [width, high * lines.length];
};
