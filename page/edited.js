// What an editor shows besides the text: line numbers, indentation guides, spaces and tabs, other places with the selected text, line and column. In a window ui/element_tree.lua draws it. A browser lets nobody
// draw inside of a field, so here a canvas lies over it. Where the letters are is measured in a hidden element that breaks its lines like the field. Only the lines that are seen are looked at.
import * as code_colors from "./ui/code_colors.js";
import { lay_over, put_behind } from "./colored.js";
import { foreign_elements } from "./browser_client/dom_update.js";
/** @import { TextFieldDisplayOptions } from "./ui/elements.js" */
/** @import { Field } from "./ui/text_field.js" */

/** @typedef {{ node: HTMLTextAreaElement, field: Field, shows: TextFieldDisplayOptions, numbers: boolean }} Wanted */

/** Longer texts are only wrapped or not (UTF-16 units). */
const LONGEST = 2 ** 18;
/** So many spaces and tabs are drawn at most, and longer selected texts aren't looked for elsewhere (UTF-16 units). */
const MOST_BLANKS = 5000, MOST_SAME = 200;
/** What letters are counted in for the size of a selection. */
const MOST_COUNTED = 1000000;
/** Between the numbers and the text (px). */
const GAP = 12;

const SHEET = new CSSStyleSheet();
SHEET.replaceSync(`
.edited_text { position: absolute; box-sizing: border-box; margin: 0; border-style: solid; border-color: transparent; overflow: hidden; white-space: pre-wrap; overflow-wrap: break-word; visibility: hidden; pointer-events: none; user-select: none; }
.edited_canvas { position: absolute; pointer-events: none; }
.edited_place { color: CanvasText; background: Canvas; position: absolute; pointer-events: none; padding: 0.125rem 0.5rem; border-radius: 0.375rem; font-size: 0.8125rem; visibility: hidden; }
textarea:hover ~ .edited_place, .edited_place[data-stays] { visibility: visible; }
textarea:read-only:read-only { caret-color: transparent; }
textarea:read-only ~ .edited_place { visibility: hidden; }
`);
document.adoptedStyleSheets.push(SHEET);

const letters = new Intl.Segmenter();
/** @param {string} text */
const size_of = (text) => {
	let size = 0;
	for (const _ of letters.segment(text)) size++;
	return size;
};
/** @param {number} count @param {string} one */
const counted = (count, one) => `${count} ${one}${count === 1 ? "" : "s"}`;
/** @param {string} ink as a browser computes it @param {(ink: number) => number} of */
function color_by(ink, of) {
	const [red = 0, green = 0, blue = 0] = (ink.match(/\d+/g) ?? []).map(Number), color = of(0xff000000 + red * 65536 + green * 256 + blue);
	return `#${(color % 2 ** 24).toString(16).padStart(6, "0")}${Math.floor(color / 2 ** 24).toString(16).padStart(2, "0")}`;
}

class EditedField {
	#node;
	/** @type {Wanted} */
	#wanted;
	#text = document.createTextNode("");
	#mirror = document.createElement("pre");
	#canvas = document.createElement("canvas");
	#place = document.createElement("div");
	/** Where the lines begin. */
	#lines = [0];
	/** One level of indentation: 0 for a tab, or as many spaces. */
	#unit = 0;
	#gutter = 0;
	#frame = 0;
	#range = document.createRange();
	#later = () => { this.#frame ||= requestAnimationFrame(() => { this.#frame = 0; this.#draw(); }); };
	#selected = () => { if (document.activeElement === this.#node) this.#later(); };
	#sizes = new ResizeObserver(this.#later);

	/** @param {Wanted} wanted */
	constructor(wanted) {
		const node = this.#node = wanted.node;
		this.#wanted = wanted;
		this.#mirror.className = "edited_text";
		this.#canvas.className = "edited_canvas";
		this.#place.className = "edited_place";
		for (const one of [this.#mirror, this.#canvas, this.#place]) {
			one.ariaHidden = "true";
			one.inert = true;
			foreign_elements.set(one, true);
		}
		this.#mirror.append(this.#text, "\u200b");
		node.addEventListener("scroll", this.#later, { passive: true });
		document.addEventListener("selectionchange", this.#selected);
		this.#sizes.observe(node);
		this.#read(node.value);
	}

	/** @param {string} value */
	#read(value) {
		this.#text.data = value;
		this.#lines = [0];
		if (value.length > LONGEST) return;
		for (let at = value.indexOf("\n"); at >= 0; at = value.indexOf("\n", at + 1)) this.#lines.push(at + 1);
		const indent = value.match(/^(\t| {2,})\S/m)?.[1];
		this.#unit = !indent || indent === "\t" ? 0 : indent.length;
	}

	/** @param {Wanted} wanted */
	update(wanted) {
		const node = this.#node, { value, style } = node;
		this.#wanted = wanted;
		if (value !== this.#text.data) this.#read(value);
		style.whiteSpace = wanted.shows.wraps ? "" : "pre";
		style.overflowX = wanted.shows.wraps ? "" : "auto";
		const pen = this.#canvas.getContext("2d");
		if (pen) pen.font = getComputedStyle(node).font;
		// Beside the field and not within: what is within is scrolled sideways.
		this.#gutter = pen && wanted.numbers && value.length <= LONGEST ? Math.ceil(pen.measureText("0".repeat(Math.max(2, String(this.#lines.length).length))).width) + GAP : 0;
		style.marginInlineStart = this.#gutter ? `${this.#gutter}px` : "";
		style.width = this.#gutter ? `calc(100% - ${this.#gutter}px)` : "";
		for (const one of [this.#mirror, this.#canvas, this.#place]) put_behind(node, one);
		this.#later();
	}

	close() {
		cancelAnimationFrame(this.#frame);
		this.#sizes.disconnect();
		for (const one of [this.#mirror, this.#canvas, this.#place]) one.remove();
		this.#node.removeEventListener("scroll", this.#later);
		document.removeEventListener("selectionchange", this.#selected);
		Object.assign(this.#node.style, { whiteSpace: "", overflowX: "", marginInlineStart: "", width: "" });
	}

	/** @param {number} from @param {number} to */
	#rects(from, to) {
		this.#range.setStart(this.#text, from);
		this.#range.setEnd(this.#text, Math.min(to, this.#text.data.length));
		return this.#range.getClientRects();
	}
	/** Of the first letter of a line. @param {number} line from 0 */
	#head(line) {
		const at = this.#lines[line] ?? 0;
		return at < this.#text.data.length ? this.#rects(at, at + 1)[0] : this.#mirror.lastChild && (this.#range.selectNode(this.#mirror.lastChild), this.#range.getClientRects()[0]);
	}

	#draw() {
		const node = this.#node, { shows, numbers } = this.#wanted, text = this.#text.data, canvas = this.#canvas, pen = canvas.getContext("2d");
		// What was typed since then is there with the next update.
		if (!pen || !node.isConnected || text !== node.value) return;
		const style = getComputedStyle(node), ink = style.caretColor, gutter = this.#gutter, dense = devicePixelRatio;
		lay_over(node, this.#mirror);
		if (this.#wanted.field.sought) this.#go_there();
		this.#mirror.scrollTop = node.scrollTop;
		this.#mirror.scrollLeft = node.scrollLeft;
		const wide = node.clientWidth + gutter, high = node.clientHeight;
		Object.assign(canvas.style, { left: `${node.offsetLeft - gutter}px`, top: `${node.offsetTop + node.clientTop}px`, width: `${wide}px`, height: `${high}px` });
		canvas.width = Math.ceil(wide * dense);
		canvas.height = Math.ceil(high * dense);
		pen.scale(dense, dense);
		this.#say();
		if (text.length > LONGEST) return;
		const frame = canvas.getBoundingClientRect(), last = this.#lines.length - 1;
		// The last line that begins above this place.
		const line_at = (/** @type {number} */ y) => {
			let from = 0, to = last;
			while (from < to) {
				const middle = Math.ceil((from + to) / 2);
				if ((this.#head(middle)?.top ?? 0) <= y) from = middle;
				else to = middle - 1;
			}
			return from;
		};
		const first = line_at(frame.top), end = line_at(frame.bottom);
		const faint = color_by(ink, code_colors.faint), quiet = color_by(ink, (color) => color % 0x1000000 + 0x70000000);
		const from = this.#lines[first] ?? 0, to = end < last ? (this.#lines[end + 1] ?? 0) - 1 : text.length;
		if (numbers) {
			const [own, until] = [node.selectionStart, node.selectionEnd].map((at) => text.slice(0, at).split("\n").length - 1), caret = node.selectionDirection === "backward" ? own : until;
			pen.font = style.font;
			pen.textAlign = "right";
			pen.textBaseline = "middle";
			for (let line = first; line <= end; line++) {
				const head = this.#head(line);
				if (!head) continue;
				pen.fillStyle = line === caret ? ink : quiet;
				pen.fillText(String(line + 1), gutter - GAP, head.top + head.height / 2 - frame.top);
			}
		}
		pen.beginPath();
		pen.rect(gutter, 0, wide - gutter, high);
		pen.clip();
		if (shows.has_selection_match_highlights) this.#draw_same(pen, frame, from, to, color_by(ink, code_colors.get_selection_match_background_color));
		if (shows.guides) this.#draw_guides(pen, frame, first, end, faint);
		if (shows.spaces) this.#draw_blanks(pen, frame, from, to, quiet);
	}

	/** @param {CanvasRenderingContext2D} pen @param {DOMRect} frame @param {number} from @param {number} to @param {string} color */
	#draw_same(pen, frame, from, to, color) {
		const { selectionStart, selectionEnd } = this.#node, text = this.#text.data, wanted = text.slice(selectionStart, Math.min(selectionEnd, selectionStart + MOST_SAME + 1));
		if (!wanted.trim() || wanted.length > MOST_SAME || wanted.includes("\n")) return;
		const is_word = (/** @type {number} */ at) => /[\p{L}\p{N}\p{M}_]/u.test(text[at] ?? "");
		// A whole word is only marked as one.
		const is_whole = /^[\p{L}\p{N}\p{M}_]+$/u.test(wanted) && !is_word(selectionStart - 1) && !is_word(selectionEnd);
		pen.fillStyle = color;
		for (let at = text.indexOf(wanted, from); at >= 0 && at < to; at = text.indexOf(wanted, at + wanted.length)) {
			if (at === selectionStart || is_whole && (is_word(at - 1) || is_word(at + wanted.length))) continue;
			for (const { left, top, width, height } of this.#rects(at, at + wanted.length)) pen.fillRect(left - frame.left, top - frame.top, width, height);
		}
	}

	/** @param {CanvasRenderingContext2D} pen @param {DOMRect} frame @param {number} first @param {number} end @param {string} color */
	#draw_guides(pen, frame, first, end, color) {
		const text = this.#text.data, unit = this.#unit;
		/** @type {(number[] | undefined)[]} */
		const places = [];
		for (let line = first; line <= end; line++) {
			const at = this.#lines[line] ?? 0, stop = line + 1 < this.#lines.length ? (this.#lines[line + 1] ?? 0) - 1 : text.length;
			const indent = text.slice(at, Math.min(stop, at + 200)).match(/^[ \t]*/)?.[0] ?? "", all = [];
			if (at + indent.length >= stop) {
				places.push(undefined);
				continue;
			}
			let wide = 0;
			for (let i = 0; i < indent.length; i++) {
				const is_tab = indent[i] === "\t", rect = is_tab || unit > 0 && wide % unit === 0 ? this.#rects(at + i, at + i + 1)[0] : undefined;
				if (rect) all.push(rect.left);
				wide = is_tab ? 0 : wide + 1;
			}
			places.push(all);
		}
		pen.fillStyle = color;
		for (let i = 0, above = /** @type {number[]} */ ([]); i < places.length; i++) {
			const below = places.slice(i).find((one) => one) ?? [], now = places[i] ?? (above.length < below.length ? above : below);
			above = now;
			const top = this.#head(first + i)?.top ?? 0, next = first + i + 1 < this.#lines.length ? this.#head(first + i + 1)?.top : undefined;
			for (const x of now) pen.fillRect(Math.floor(x - frame.left), top - frame.top, 1, (next ?? frame.bottom) - top);
		}
	}

	/** @param {CanvasRenderingContext2D} pen @param {DOMRect} frame @param {number} from @param {number} to @param {string} color */
	#draw_blanks(pen, frame, from, to, color) {
		const text = this.#text.data;
		pen.strokeStyle = pen.fillStyle = color;
		let count = 0;
		for (let at = from; at < to && count < MOST_BLANKS; at++) {
			if (text[at] !== " " && text[at] !== "\t") continue;
			count++;
			const rect = this.#rects(at, at + 1)[0];
			if (!rect) continue;
			const x = rect.left - frame.left, y = rect.top + rect.height / 2 - frame.top;
			pen.beginPath();
			if (text[at] === " ") {
				pen.arc(x + rect.width / 2, y, 1, 0, 2 * Math.PI);
				pen.fill();
				continue;
			}
			const right = x + Math.max(4, rect.width - 3);
			pen.moveTo(x + 2, y);
			pen.lineTo(right, y);
			pen.moveTo(right - 3, y - 3);
			pen.lineTo(right, y);
			pen.lineTo(right - 3, y + 3);
			pen.stroke();
		}
	}

	/** Scrolls what is selected into the middle. Selecting it doesn't scroll. */
	#go_there() {
		const node = this.#node, mirror = this.#mirror, { selectionStart: at } = node;
		this.#wanted.field.sought = false;
		mirror.scrollTop = mirror.scrollLeft = 0;
		const rect = this.#rects(at, at + 1)[0], frame = mirror.getBoundingClientRect();
		if (!rect) return;
		node.scrollTop = rect.top - frame.top - (node.clientHeight - rect.height) / 2;
		node.scrollLeft = rect.left - frame.left < node.clientWidth * 0.75 ? 0 : rect.left - frame.left - node.clientWidth / 2;
	}

	/** Line, column and selection, as lua/pdog/caret_description.lua has them. */
	#say() {
		const node = this.#node, { is_cursor_position_visible: place, place_stays } = this.#wanted.shows, out = this.#place, text = this.#text.data, { selectionStart: from, selectionEnd: to } = node;
		out.hidden = !place;
		if (!place) return;
		if (from === to) {
			const start = text.lastIndexOf("\n", from - 1) + 1, line = text.slice(0, from).split("\n").length;
			out.textContent = `Line ${line}, column ${size_of(text.slice(from > 0 ? start : 0, from)) + 1}`;
		} else {
			const selected = text.slice(from, to), lines = selected.split("\n").length;
			out.textContent = `${lines > 1 ? `${counted(lines, "line")}${to - from > MOST_COUNTED ? "" : ", "}` : ""}${to - from > MOST_COUNTED ? "" : counted(size_of(selected), "character")} selected`;
		}
		out.toggleAttribute("data-stays", place_stays);

		const { offsetParent } = node, across = offsetParent instanceof HTMLElement ? offsetParent.clientWidth - node.offsetLeft - node.clientWidth : 0;
		out.style.insetInlineEnd = `${across + 8}px`;
		out.style.top = `${node.offsetTop + node.clientHeight - out.offsetHeight - 4}px`;
	}
}

/** Those of one page. */
export class EditedTexts {
	/** @type {Map<HTMLTextAreaElement, EditedField>} */
	#all = new Map();

	/** Before what else lies over a field, as it can change its size. @param {Wanted[]} fields all that are there now */
	update(fields) {
		const wanted = new Map(fields.map((one) => [one.node, one]));
		for (const [node, one] of this.#all) {
			if (wanted.has(node)) continue;
			one.close();
			this.#all.delete(node);
		}
		for (const [node, one] of wanted) {
			const known = this.#all.get(node) ?? new EditedField(one);
			this.#all.set(node, known);
			known.update(one);
		}
	}

	close() {
		for (const one of this.#all.values()) one.close();
		this.#all.clear();
	}
}
