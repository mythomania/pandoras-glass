// Shows a specimen of a font file in a page, for lua/browser_client/opening_fonts.lua, which describes the functions. The browser draws all
// text with the font file itself.
/** @import { Surface } from "../browser_client/canvas_document.js" */
/** @import { Specimen, ToShow } from "../browser_client/opening_fonts.js" */

const SIZES = [14, 18, 24, 36, 48, 72];
// Characters in each part of the grid. A part gets its content when it is about to be scrolled into view, and requests the names of its
// characters together, so this must not exceed MOST in lua/pdog/font_views.lua.
const PART = 256;
// CSS pixels. NEAR: how far outside of the visible area parts get their content.
const CELL = 52, NEAR = 800;

const sheet = new CSSStyleSheet();
sheet.replaceSync(`
:host { overflow: auto; }
section { padding: 0 16px 16px; }
h2, .size { font-size: 0.8em; font-weight: normal; opacity: 0.7; margin: 14px 0 2px; }
h2 b { font-size: 1.2em; font-weight: normal; margin-right: 0.6em; }
.sample { overflow-wrap: anywhere; line-height: normal; }
.axis { display: flex; gap: 0.75em; align-items: center; max-width: 560px; margin-top: 6px; }
.axis input { flex: 1; min-width: 0; accent-color: currentColor; }
.axis output { min-width: 4em; text-align: right; font-variant-numeric: tabular-nums; }
.part { display: grid; grid-template-columns: repeat(auto-fill, ${CELL}px); grid-auto-rows: ${CELL}px; }
.part button { all: unset; display: grid; place-items: center; font: inherit; font-size: 28px; line-height: 1; border-radius: 6px; cursor: pointer; overflow: hidden; }
.part button:hover { background: color-mix(in srgb, currentColor 10%, transparent); }
.part button:focus-visible { outline: 2px solid currentColor; outline-offset: -2px; }
.drawn { font-family: var(--specimen); font-variation-settings: var(--axes, normal); font-feature-settings: var(--features, normal); }
`);

let count = 0;

/** @param {string} name @param {string} [text] @param {string} [className] */
function made(name, text, className) {
	const node = document.createElement(name);
	if (text !== undefined) node.textContent = text;
	if (className !== undefined) node.className = className;
	return node;
}
/** Formats axes or features for font-variation-settings and font-feature-settings. @param {Map<string, number>} all */
const settings = (all) => [...all].map(([tag, value]) => `${JSON.stringify(tag)} ${value}`).join(", ") || "normal";

/** @param {ToShow} options @returns {Specimen} */
export default function font_specimen(options) {
	const family = `specimen-${++count}`;
	const font = new FontFace(family, `url(${JSON.stringify(new URL(options.address, document.baseURI).href)})`);
	const body = made("div"), samples = SIZES.map((size) => {
		const node = made("div", "", "sample drawn");
		node.style.fontSize = `${size}px`;
		node.dir = "auto";
		return node;
	});
	body.style.setProperty("--specimen", JSON.stringify(family));
	/** @type {Map<string, (value: number | undefined) => void>} */
	const sliders = new Map();
	/** @type {string | undefined} */
	let trouble;
	/** @type {(() => void) | undefined} */
	let hears;
	document.fonts.add(font);
	font.load().catch(() => {
		trouble = "the browser can't read it";
		hears?.();
	});

	/** @type {Map<Element, () => void>} */
	const waits = new Map();
	/** @type {IntersectionObserver | undefined} */
	let near;
	const seen = (/** @type {IntersectionObserverEntry[]} */ entries) => {
		for (const { target, isIntersecting } of entries) {
			if (!isIntersecting) continue;
			near?.unobserve(target);
			waits.get(target)?.();
			waits.delete(target);
		}
	};

	/** @param {HTMLElement} part @param {number[]} codes */
	function fill(part, codes) {
		const cells = codes.map((code) => {
			const cell = made("button", String.fromCodePoint(code)), hex = `U+${code.toString(16).toUpperCase().padStart(4, "0")}`;
			cell.title = hex;
			cell.setAttribute("aria-label", hex);
			cell.onclick = () => options.copy(String.fromCodePoint(code));
			return cell;
		});
		part.style.minHeight = "";
		part.replaceChildren(...cells);
		options.names(codes, (/** @type {string[]} */ names) => cells.forEach((cell, i) => {
			if (!names[i]) return;
			cell.title += ` ${names[i]}`;
			cell.setAttribute("aria-label", cell.title);
		}));
	}

	/** @type {Surface & Record<string, unknown>} */
	const surface = {
		is: () => ({ role: "document" }),
		put(node) {
			const root = node.shadowRoot ?? node.attachShadow({ mode: "open" });
			root.adoptedStyleSheets = [sheet];
			if (body.parentNode !== root) root.replaceChildren(body);
			// rootMargin only applies to the root of the observer, so that has to be the element that scrolls.
			near?.disconnect();
			near = new IntersectionObserver(seen, { root: node, rootMargin: `${NEAR}px` });
			for (const part of waits.keys()) near.observe(part);
		},
		wants() {},
		/** @param {import("../font/font_face.js").FaceDescription} face @param {import("./font_views.js").Section[]} sections */
		show(face, sections) {
			near?.disconnect();
			waits.clear();
			sliders.clear();
			const top = made("section");
			for (const axis of face.variation_axes) {
				if (axis.is_hidden || axis.max_axis_value <= axis.min_axis_value) continue;
				const row = made("label", undefined, "axis"), input = document.createElement("input"), said = made("output");
				Object.assign(input, { type: "range", min: String(axis.min_axis_value), max: String(axis.max_axis_value), step: "any" });
				input.oninput = () => options.set_axis(axis.axis_tag, input.valueAsNumber);
				sliders.set(axis.axis_tag, (value = axis.default_axis_value) => {
					if (input.valueAsNumber !== value) input.value = String(value);
					said.textContent = String(Math.round(value * 10) / 10);
				});
				row.append(made("span", axis.axis_name || axis.axis_tag), input, said);
				top.append(row);
			}
			SIZES.forEach((size, i) => top.append(made("div", `${size} px`, "size"), /** @type {HTMLElement} */ (samples[i])));
			// `next` returns the next code points in the order of `code_point_ranges`. The sections count them in the same order.
			const { code_point_ranges: ranges } = face;
			let range = 0, code = ranges[0] ?? 0;
			const next = (/** @type {number} */ wanted) => {
				const codes = [];
				while (codes.length < wanted && range < ranges.length) {
					codes.push(code++);
					if (code > (ranges[range + 1] ?? 0)) code = ranges[range += 2] ?? 0;
				}
				return codes;
			};
			const all = sections.map((section) => {
				const node = made("section"), heading = made("h2");
				heading.append(made("b", section.name), section.count === 1 ? "1 character" : `${section.count.toLocaleString("en")} characters`);
				node.append(heading);
				for (let at = 0; at < section.count; at += PART) {
					const codes = next(Math.min(PART, section.count - at)), part = made("div", undefined, "part drawn");
					part.style.minHeight = `${Math.ceil(codes.length / 14) * CELL}px`;
					waits.set(part, () => fill(part, codes));
					near?.observe(part);
					node.append(part);
				}
				return node;
			});
			body.replaceChildren(top, ...all);
		},
		/** @param {string} text */
		set_text(text) {
			for (const node of samples) node.textContent = text;
		},
		/** @param {Map<string, number>} axes @param {Map<string, number>} features */
		set(axes, features) {
			body.style.setProperty("--axes", settings(axes));
			body.style.setProperty("--features", settings(features));
			for (const [tag, put] of sliders) put(axes.get(tag));
		},
		get_error_message: () => trouble,
		close() {
			near?.disconnect();
			document.fonts.delete(font);
		},
	};
	return /** @type {any} In a page, a document is a Surface. */ (surface);
}
