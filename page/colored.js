// Syntax highlighting: ranges of a text are colored by the CSS Custom Highlight API, so its element stays as it is. That doesn't reach into fields: a browser shows the text of a field in one color, so the same text lies over it in a `pre` that nothing can press and nobody is told of, which is colored
// instead. The field's own is transparent, and everything else about it is as always: caret, selection, undo, spelling. Where a browser doesn't have that, the text stays plain.
import * as code_colors from "./ui/code_colors.js";
import { foreign_elements } from "./browser_client/dom_update.js";
/** @import { Colors } from "./pdog/text_colors.js" */
/** @import { Operation, Result } from "./results.js" */

/** ask: tells what stands where in that text. @typedef {{ ask: (text: string, told: (result: Result<Colors>) => void) => Operation }} Colored */

/** Longer texts stay plain (UTF-16 units), as each request brings all of it. */
const LONGEST = 2 ** 18;
/** How long nobody types before the colors are asked for (ms). */
const RESTS_MS = 200;

/** Has the colors, too, so a shadow tree with colored text in it needs it as well. */
export const SHEET = new CSSStyleSheet();
SHEET.replaceSync(`
.colored_text {
	position: absolute;
	box-sizing: border-box;
	margin: 0;
	border-style: solid;
	border-color: transparent;
	overflow: hidden;
	white-space: pre-wrap;
	overflow-wrap: break-word;
	pointer-events: none;
	user-select: none;
}
textarea[data-colored], textarea[data-colored]::selection { color: transparent; }
/* As in ui/styles.lua, whose rule takes currentcolor, which is transparent here. */
textarea[data-colored]::selection { background: var(--chosen-text, color-mix(in srgb, var(--ink) 25%, transparent)); }
textarea[data-colored] { caret-color: var(--ink); }
/* The colors of the system are the user's choice. */
@media (forced-colors: active) {
	.colored_text { display: none; }
	textarea[data-colored], textarea[data-colored]::selection { color: revert; }
}
`);
document.adoptedStyleSheets.push(SHEET);
/** What makes lines break at the same places. */
const SAME = /** @type {const} */ (["font", "letterSpacing", "wordSpacing", "lineHeight", "tabSize", "padding", "borderWidth", "direction", "unicodeBidi", "textAlign", "wordBreak", "whiteSpace"]);

/** By the color, for all texts of the page. @type {Map<number, Highlight>} */
const highlights = new Map();
/** @param {number} color 0xAARRGGBB */
function highlight_of(color) {
	const known = highlights.get(color);
	if (known) return known;
	const made = new Highlight(), hex = (color % 2 ** 24).toString(16).padStart(6, "0");
	highlights.set(color, made);
	SHEET.insertRule(`::highlight(code-${hex}) { color: #${hex}; }`);
	CSS.highlights.set(`code-${hex}`, made);
	return made;
}

/** Who has nothing for "function.call" takes "function". @param {Map<string, number>} colors @param {string} name */
function color_of(colors, name) {
	for (let one = name; one; one = one.slice(0, Math.max(0, one.lastIndexOf(".")))) {
		const color = colors.get(one);
		if (color !== undefined) return color;
	}
	return undefined;
}

/**
 * Puts an element behind a field in the page, if it isn't there yet. Others that lie over the field can be between them: to move it would take the ranges of its text away.
 * @param {HTMLTextAreaElement} node
 * @param {HTMLElement} over
 */
export function put_behind(node, over) {
	let one = node.nextElementSibling;
	while (one && one !== over && foreign_elements.get(one)) one = one.nextElementSibling;
	if (one !== over) node.after(over);
}

/**
 * What lies over a field isn't of the page's own elements, which browser_client/dom_update.lua leaves alone then.
 * @param {HTMLElement} over
 */
export function keep_as_guest(over) {
	foreign_elements.set(over, true);
}

/**
 * Lays an element with the same text exactly over a field, without the scroll bar. It's the field's next sibling, or one after it.
 * @param {HTMLTextAreaElement} node
 * @param {HTMLElement} over
 */
export function lay_over(node, over) {
	const style = getComputedStyle(node);
	for (const name of SAME) if (over.style[name] !== style[name]) over.style[name] = style[name];
	const wide = parseFloat(style.borderLeftWidth) + parseFloat(style.borderRightWidth), high = parseFloat(style.borderTopWidth) + parseFloat(style.borderBottomWidth);
	Object.assign(over.style, { left: `${node.offsetLeft}px`, top: `${node.offsetTop}px`, width: `${node.clientWidth + wide}px`, height: `${node.clientHeight + high}px` });
}

/**
 * Where bytes of UTF-8 are in the text, for places that only go forward.
 * @param {string} text
 */
export function places_in(text) {
	let at = 0, bytes = 0;
	return (/** @type {number} */ byte) => {
		while (bytes < byte && at < text.length) {
			const code = text.codePointAt(at) ?? 0;
			bytes += code < 0x80 ? 1 : code < 0x800 ? 2 : code < 0x10000 ? 3 : 4;
			at += code < 0x10000 ? 1 : 2;
		}
		return at;
	};
}

/** The colors of one text. */
class Coloring {
	#colored;
	#text = document.createTextNode("");
	#ink = "";
	/** @type {Colors | undefined} */
	#colors;
	/** @type {{ highlight: Highlight, range: Range }[]} */
	#ranges = [];
	/** @type {Operation | undefined} */
	#running;
	/** @type {ReturnType<typeof setTimeout> | undefined} */
	#timer;

	/** @param {Colored} colored */
	constructor(colored) {
		this.#colored = colored;
	}

	/** @param {Colored} colored */
	is_of(colored) {
		return this.#colored === colored;
	}

	/**
	 * It's shown there now, in that color.
	 * @param {Text} text
	 * @param {string} ink
	 */
	show(text, ink) {
		if (text !== this.#text) {
			this.#text = text;
			this.#colors = undefined;
			this.#clear();
			this.#ask();
		}
		if (ink === this.#ink) return;
		this.#ink = ink;
		this.#draw();
	}

	/** Until it's known better, the colors stay where they are. */
	changed() {
		this.#colors = undefined;
		clearTimeout(this.#timer);
		this.#timer = setTimeout(() => this.#ask(), RESTS_MS);
	}

	close() {
		clearTimeout(this.#timer);
		this.#running?.cancel();
		this.#clear();
	}

	#ask() {
		this.#running?.cancel();
		const text = this.#text.data;
		this.#running = this.#colored.ask(text, (result) => {
			if (result.discriminator !== "done" || text !== this.#text.data) return;
			this.#colors = result.value;
			this.#draw();
		});
	}

	#clear() {
		for (const { highlight, range } of this.#ranges) highlight.delete(range);
		this.#ranges = [];
	}

	#draw() {
		const colors = this.#colors;
		if (!colors || !this.#ink) return;
		this.#clear();
		const [red = 0, green = 0, blue = 0] = (this.#ink.match(/\d+/g) ?? []).map(Number);
		const by_name = code_colors.get_syntax_colors(0xff000000 + red * 65536 + green * 256 + blue), of_names = colors.names.map((name) => color_of(by_name, name));
		const { token_ranges } = colors, place = places_in(this.#text.data);
		for (let i = 0; i + 2 < token_ranges.length; i += 3) {
			const from = place(token_ranges[i] ?? 0), to = place(token_ranges[i + 1] ?? 0), color = of_names[(token_ranges[i + 2] ?? 0) - 1];
			if (color === undefined) continue;
			const range = document.createRange(), highlight = highlight_of(color);
			range.setStart(this.#text, from);
			range.setEnd(this.#text, to);
			highlight.add(range);
			this.#ranges.push({ highlight, range });
		}
	}
}

class ColoredField {
	#node;
	#coloring;
	#over = document.createElement("pre");
	#text = document.createTextNode("");
	#sizes = new ResizeObserver(() => this.#place());
	#scrolled = () => this.#follow();

	/** @param {HTMLTextAreaElement} node @param {Colored} colored */
	constructor(node, colored) {
		this.#node = node;
		this.#coloring = new Coloring(colored);
		this.#over.className = "colored_text";
		this.#over.ariaHidden = "true";
		this.#over.inert = true;
		// Otherwise a line break at the end would have no line of its own, as it has one in a field.
		this.#over.append(this.#text, "\u200b");
		keep_as_guest(this.#over);
		node.addEventListener("scroll", this.#scrolled, { passive: true });
		this.#sizes.observe(node);
		this.#text.data = node.value;
	}

	/** @param {Colored} colored */
	is_of(colored) {
		return this.#coloring.is_of(colored);
	}

	update() {
		const node = this.#node, { value } = node, before = this.#text.data;
		put_behind(node, this.#over);
		if (value !== before) {
			let from = 0, same = 0;
			const most = Math.min(value.length, before.length);
			while (from < most && value[from] === before[from]) from++;
			while (same < most - from && value[value.length - 1 - same] === before[before.length - 1 - same]) same++;
			// The ranges move along.
			this.#text.replaceData(from, before.length - from - same, value.slice(from, value.length - same));
			this.#coloring.changed();
		}
		this.#place();
	}

	close() {
		this.#coloring.close();
		this.#sizes.disconnect();
		this.#over.remove();
		this.#node.removeEventListener("scroll", this.#scrolled);
		delete this.#node.dataset.colored;
	}

	#place() {
		const node = this.#node, over = this.#over;
		if (!node.isConnected) return;
		delete node.dataset.colored;
		const ink = getComputedStyle(node).color;
		lay_over(node, over);
		over.style.color = ink;
		node.style.setProperty("--ink", ink);
		node.dataset.colored = "";
		this.#follow();
		this.#coloring.show(this.#text, ink);
	}

	#follow() {
		this.#over.scrollTop = this.#node.scrollTop;
		this.#over.scrollLeft = this.#node.scrollLeft;
	}
}

/** One that isn't in a field. */
class ColoredText {
	#node;
	#coloring;

	/** @param {HTMLElement} node @param {Colored} colored */
	constructor(node, colored) {
		this.#node = node;
		this.#coloring = new Coloring(colored);
	}

	/** @param {Colored} colored */
	is_of(colored) {
		return this.#coloring.is_of(colored);
	}

	update() {
		// Another text has another node (browser_client/dom_update.lua).
		const text = this.#node.firstChild;
		if (text instanceof Text) this.#coloring.show(text, getComputedStyle(this.#node).color);
	}

	close() {
		this.#coloring.close();
	}
}

/** Those of one page. */
export class ColoredTexts {
	/** @type {Map<HTMLElement, ColoredField | ColoredText>} */
	#all = new Map();

	/** @param {{ node: HTMLElement, coloring: Colored }[]} texts all that are there now, of fields and others */
	update(texts) {
		if (!("highlights" in CSS)) return;
		const wanted = new Map(texts.flatMap(({ node, coloring }) => (node instanceof HTMLTextAreaElement ? node.value : node.textContent).length <= LONGEST ? [[node, coloring]] : []));
		for (const [node, one] of this.#all) {
			const colored = wanted.get(node);
			if (colored && one.is_of(colored)) continue;
			one.close();
			this.#all.delete(node);
		}
		for (const [node, colored] of wanted) {
			const one = this.#all.get(node) ?? (node instanceof HTMLTextAreaElement ? new ColoredField(node, colored) : new ColoredText(node, colored));
			this.#all.set(node, one);
			one.update();
		}
	}

	close() {
		for (const one of this.#all.values()) one.close();
		this.#all.clear();
	}
}
