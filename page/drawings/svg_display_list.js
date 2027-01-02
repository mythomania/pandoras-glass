// Replaces draw.display_list's DisplayList for an overlay of a plane (PlaneOverlay in lua/ui/zoomable_plane.lua) in a page: draws it as elements
// of an SVG. Only has the methods that drawings use, under the names that DisplayList gives them.
/** The border is inside the box. */
/** @typedef {{ x: number, y: number, width: number, height: number, corners?: number[] | undefined, border?: number }} Shape */
/** existing_element: One that the caller created and updates. */
/** @typedef {{ tag: string, attributes: Record<string, string>, existing_element?: Element }} SvgPart */

const SVG_NAMESPACE = "http://www.w3.org/2000/svg";
/** Rounds to two decimals, to keep the attributes short. @param {number} number */
const format_number = (number) => `${Math.round(number * 100) / 100}`;
/** @param {number} color 0xAARRGGBB */
const css_color_from_argb = (color) =>
	`#${(color % 2 ** 24).toString(16).padStart(6, "0")}${Math.floor(color / 2 ** 24).toString(16).padStart(2, "0")}`;

export class SvgDisplayList {
	/** @type {SvgPart[]} */
	#parts = [];

	/** Draws a rectangle or, with `corners`, an ellipse. @param {Shape} shape @param {number} color */
	shape({ x, y, width, height, corners, border }, color) {
		const border_width = border === undefined ? 0 : Math.min(border, width / 2, height / 2), inset = border_width / 2;
		const paint = border === undefined ? { fill: css_color_from_argb(color) }
			: { fill: "none", stroke: css_color_from_argb(color), "stroke-width": format_number(border_width) };
		if (corners) this.#parts.push({ tag: "ellipse", attributes: { cx: format_number(x + width / 2), cy: format_number(y + height / 2),
			rx: format_number(width / 2 - inset), ry: format_number(height / 2 - inset), ...paint } });
		else this.#parts.push({ tag: "rect", attributes: { x: format_number(x + inset), y: format_number(y + inset),
			width: format_number(width - border_width), height: format_number(height - border_width), ...paint } });
	}

	/**
	 * @param {number} x @param {number} y @param {number} width @param {number} height
	 * @param {number} corner_radius
	 * @param {number | undefined} fill_color
	 * @param {number} [border_width]
	 * @param {number} [border_color]
	 */
	round_rect(x, y, width, height, corner_radius, fill_color, border_width = 0, border_color = 0) {
		const border = border_width > 0 ? { stroke: css_color_from_argb(border_color), "stroke-width": format_number(border_width) } : {};
		this.#parts.push({ tag: "rect", attributes: { x: format_number(x + border_width / 2), y: format_number(y + border_width / 2),
			width: format_number(Math.max(0, width - border_width)), height: format_number(Math.max(0, height - border_width)),
			rx: format_number(Math.max(0, corner_radius - border_width / 2)),
			fill: fill_color === undefined ? "none" : css_color_from_argb(fill_color), ...border } });
	}

	/** @param {number[]} points x1, y1, x2, y2, … @param {number} line_width @param {number} color */
	stroke(points, line_width, color) {
		this.#parts.push({ tag: "polyline", attributes: { points: points.map(format_number).join(" "), fill: "none",
			stroke: css_color_from_argb(color), "stroke-width": format_number(line_width), "stroke-linecap": "round", "stroke-linejoin": "round" } });
	}

	/** Adds an existing element. update_svg() doesn't change its attributes and content. @param {Element} element */
	add_element(element) {
		this.#parts.push({ tag: element.localName, attributes: {}, existing_element: element });
	}

	/** Updates the SVG to show what was drawn, reusing its elements. @param {Element} svg */
	update_svg(svg) {
		this.#parts.forEach(({ tag, attributes, existing_element }, index) => {
			let element = svg.children[index];
			if (existing_element) {
				if (element !== existing_element) if (element) element.replaceWith(existing_element); else svg.append(existing_element);
				return;
			}
			if (element?.localName !== tag) {
				const previous_element = element;
				element = document.createElementNS(SVG_NAMESPACE, tag);
				if (previous_element) previous_element.replaceWith(element); else svg.append(element);
			}
			for (const { name } of [...element.attributes]) if (!(name in attributes)) element.removeAttribute(name);
			for (const [name, value] of Object.entries(attributes)) if (element.getAttribute(name) !== value) element.setAttribute(name, value);
		});
		while (svg.children.length > this.#parts.length) svg.lastElementChild?.remove();
	}
}
