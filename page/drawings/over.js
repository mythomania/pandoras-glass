// What is drawn over a plane (ui/plane.lua's Over), as the elements of an SVG: a display list as far as drawings use one.
/** @typedef {{ x: number, y: number, w: number, h: number, corners?: number[] | undefined, border?: number }} Box */
/** node: made and kept by whoever draws it. */
/** @typedef {{ tag: string, all: Record<string, string>, lines?: { lines: string[], x: number, high: number }, node?: Element }} Piece */
import { family } from "./drawn.js";

const SVG = "http://www.w3.org/2000/svg";
/** Enough for a tenth of a pixel, and shorter. @param {number} n */
const at = (n) => `${Math.round(n * 100) / 100}`;
/** @param {number} color 0xAARRGGBB */
const paint = (color) => `#${(color % 2 ** 24).toString(16).padStart(6, "0")}${Math.floor(color / 2 ** 24).toString(16).padStart(2, "0")}`;

export class Over {
	/** @type {Piece[]} */
	#pieces = [];

	/** The border lies inside the box. @param {Box} box @param {number} color */
	shape({ x, y, w, h, corners, border }, color) {
		const wide = border === undefined ? 0 : Math.min(border, w / 2, h / 2), half = wide / 2;
		const look = border === undefined ? { fill: paint(color) } : { fill: "none", stroke: paint(color), "stroke-width": at(wide) };
		if (corners) this.#pieces.push({ tag: "ellipse", all: { cx: at(x + w / 2), cy: at(y + h / 2), rx: at(w / 2 - half), ry: at(h / 2 - half), ...look } });
		else this.#pieces.push({ tag: "rect", all: { x: at(x + half), y: at(y + half), width: at(w - wide), height: at(h - wide), ...look } });
	}

	/**
	 * @param {number} x @param {number} y @param {number} w @param {number} h
	 * @param {number} round
	 * @param {number | undefined} fill
	 * @param {number} [border]
	 * @param {number} [color] of the border
	 */
	round_rect(x, y, w, h, round, fill, border = 0, color = 0) {
		this.#pieces.push({ tag: "rect", all: { x: at(x + border / 2), y: at(y + border / 2), width: at(Math.max(0, w - border)), height: at(Math.max(0, h - border)), rx: at(Math.max(0, round - border / 2)),
			fill: fill === undefined ? "none" : paint(fill), ...border > 0 ? { stroke: paint(color), "stroke-width": at(border) } : {} } });
	}

	/** @param {number[]} line x1, y1, x2, y2, … @param {number} wide @param {number} color */
	stroke(line, wide, color) {
		this.#pieces.push({ tag: "polyline", all: { points: line.map(at).join(" "), fill: "none", stroke: paint(color), "stroke-width": at(wide), "stroke-linecap": "round", "stroke-linejoin": "round" } });
	}

	/** @param {ReturnType<typeof import("./drawn.js").lay_out>} text @param {number} x @param {number} y its top @param {number} color */
	text({ lines, size, ascent, high }, x, y, color) {
		this.#pieces.push({ tag: "text", all: { y: at(y + ascent), fill: paint(color), "font-size": at(size), "font-family": family(), "font-weight": "400" }, lines: { lines, x, high } });
	}

	/** @param {Element} node whose attributes and content stay as they are */
	node(node) {
		this.#pieces.push({ tag: node.localName, all: {}, node });
	}

	/** Has the SVG show what is in it, with the elements that it has already. @param {Element} svg */
	put(svg) {
		this.#pieces.forEach(({ tag, all, lines, node: own }, i) => {
			let node = svg.children[i];
			if (own) {
				if (node !== own) if (node) node.replaceWith(own); else svg.append(own);
				return;
			}
			if (node?.localName !== tag) {
				const old = node;
				node = document.createElementNS(SVG, tag);
				if (old) old.replaceWith(node); else svg.append(node);
			}
			for (const { name } of [...node.attributes]) if (!(name in all)) node.removeAttribute(name);
			for (const [name, value] of Object.entries(all)) if (node.getAttribute(name) !== value) node.setAttribute(name, value);
			if (!lines) return;
			const { x, high } = lines, key = lines.lines.join("\n");
			if (node.textContent !== key.replaceAll("\n", "") || node.children.length !== lines.lines.length) node.replaceChildren(...lines.lines.map((line) => {
				const part = document.createElementNS(SVG, "tspan");
				part.textContent = line;
				return part;
			}));
			[...node.children].forEach((part, i) => {
				part.setAttribute("x", at(x));
				part.setAttribute("dy", i === 0 ? "0" : at(high));
			});
		});
		while (svg.children.length > this.#pieces.length) svg.lastElementChild?.remove();
	}
}
