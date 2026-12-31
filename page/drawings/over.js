// Replaces draw.list's DisplayList for an overlay of a plane (PlaneOverlay in lua/ui/zoomable_plane.lua) in a page: draws it as elements
// of an SVG. Only has the methods that drawings use.
/** @typedef {{ x: number, y: number, w: number, h: number, corners?: number[] | undefined, border?: number }} Box */
/** node: An element that the caller created and updates. */
/** @typedef {{ tag: string, all: Record<string, string>, node?: Element }} Piece */

const SVG = "http://www.w3.org/2000/svg";
/** Rounds to two decimals, to keep the attributes short. @param {number} n */
const at = (n) => `${Math.round(n * 100) / 100}`;
/** @param {number} color 0xAARRGGBB */
const paint = (color) => `#${(color % 2 ** 24).toString(16).padStart(6, "0")}${Math.floor(color / 2 ** 24).toString(16).padStart(2, "0")}`;

export class Over {
	/** @type {Piece[]} */
	#pieces = [];

	/** Draws a rectangle or, with `corners`, an ellipse. The border is inside the box. @param {Box} box @param {number} color */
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
	 * @param {number} [color] The color of the border.
	 */
	round_rect(x, y, w, h, round, fill, border = 0, color = 0) {
		this.#pieces.push({ tag: "rect", all: { x: at(x + border / 2), y: at(y + border / 2), width: at(Math.max(0, w - border)), height: at(Math.max(0, h - border)), rx: at(Math.max(0, round - border / 2)),
			fill: fill === undefined ? "none" : paint(fill), ...border > 0 ? { stroke: paint(color), "stroke-width": at(border) } : {} } });
	}

	/** @param {number[]} line x1, y1, x2, y2, … @param {number} wide @param {number} color */
	stroke(line, wide, color) {
		this.#pieces.push({ tag: "polyline", all: { points: line.map(at).join(" "), fill: "none", stroke: paint(color), "stroke-width": at(wide), "stroke-linecap": "round", "stroke-linejoin": "round" } });
	}

	/** Adds an existing element. put() doesn't change its attributes and content. @param {Element} node */
	node(node) {
		this.#pieces.push({ tag: node.localName, all: {}, node });
	}

	/** Updates the SVG to show what was drawn, reusing its elements. @param {Element} svg */
	put(svg) {
		this.#pieces.forEach(({ tag, all, node: own }, i) => {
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
		});
		while (svg.children.length > this.#pieces.length) svg.lastElementChild?.remove();
	}
}
