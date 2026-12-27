// The text of a field in a page. Typing, the caret, taking back and copying are the browser's; this knows only what the text is
// and what is wanted of the element. In a page it stands for lua/ui/field.lua.
import { Changes } from "../things/changes.js";
import { difference } from "../differences.js";
/** @import { Difference } from "../differences.js" */
/** What stands in the text there, in bytes. @typedef {{ from_byte: number, to_byte: number, name: string }} Mark */

/** @typedef {{ anchor: number, caret: number }} Selection */
/** @param {string} text */
export const version = (text) => text;
/** @param {string} one */
export const text_of = (one) => one;
/** @param {string} one @param {number} most */
export const text_within = (one, most) => one.length <= most ? one : undefined;
/** @param {string} a @param {string} b */
export const is_same = (a, b) => a === b;
/** Strings are shared by themselves. @param {string} one @param {string} _other */
export const sharing = (one, _other) => one;

/** Of lua/text/edit.lua. @typedef {{ kind: string, parts: { pos: number, removed: string, inserted: string }[], before: Selection[], after: Selection[], at: number }} Edit */
/**
 * As the window keeps it. Taking back is the browser's, so there is nothing of it here, and what a window has there isn't used.
 * @typedef {object} Saved
 * @property {string} content a Version
 * @property {number} anchor
 * @property {number} caret
 * @property {string} affinity
 * @property {Edit[]} done
 * @property {Edit[]} undone
 */

/**
 * now_ms: only a window has a use for it.
 * @typedef {object} Options
 * @property {() => number} [now_ms]
 * @property {string | undefined} [text]
 * @property {string | undefined} [content] a Version, in place of text
 * @property {boolean} [multiline]
 * @property {boolean} [can_change]
 * @property {boolean} [password]
 * @property {((text: () => string) => void) | undefined} [changed] told of another text, but not of the one that it begins with
 */

/** @typedef {{ line?: string, around?: string[], indent?: string }} Code */
/** @typedef {{ from_byte: number, to_byte: number, text: string }} Place */

export class Field {
	/** Lines are only folded in windows. @type {undefined} */
	folding;
	#changes = new Changes();
	#has_lines;
	#can_change;
	#changed;
	/** @type {string | undefined} */
	#base;
	/** The last one. @type {{ base: string, text: string, is: Difference } | undefined} */
	#difference;

	/**
	 * @param {Options} options
	 * @param {Saved} [saved]
	 */
	constructor(options, saved) {
		this.#has_lines = options.multiline ?? false;
		this.#can_change = options.can_change ?? true;
		this.#changed = options.changed;
		/** @type {import("../colored.js").Colored | undefined} */
		this.coloring = undefined;
		/** @type {((told: (marks: Mark[]) => void) => (() => void) | undefined) | undefined} */
		this.outline = undefined;
		/** What is selected is to be scrolled to (page/edited.js). */
		this.is_sought = false;
		/** Nothing if it isn't code. @type {Code | undefined} */
		this.code = undefined;
		/** What says what is wrong in the text and how it goes on. @type {import("../helped.js").Helping | undefined} */
		this.helping = undefined;
		/** Begins editing where it can't be changed, and returns whether it has: for a double click. @type {(() => boolean) | undefined} */
		this.opens = undefined;
		/** It wants the focus; until it has it. */
		this.asks = false;
		this.on = {
			text: saved?.content ?? options.content ?? options.text ?? "",
			/** All of it is to be selected when it gets the focus. */
			is_selected: false,
			select_all() {
				this.is_selected = true;
			},
			multiline: this.#has_lines,
			/** Of the window's text, whose places are bytes: as many UTF-16 units from there, which is enough for guessing its size. @param {number} from @param {number} to */
			between(from, to) {
				return this.text.slice(from, to);
			},
			/** For whom keeps what is typed. @type {((how: string, edit: undefined) => void) | undefined} */
			heard: undefined,
			/** @param {string} text */
			set_text(text) {
				this.text = text;
			},
			/** @param {string} text */
			start_over(text) {
				this.text = text;
			},
		};
		/** @type {undefined} */
		this.begins = undefined;
		this.before = this.on.text;
		/** What was selected when it was noted, as a window counts it. @type {[number, number] | undefined} */
		this.kept = saved && [saved.anchor, saved.caret];
		/** Whether the element hasn't got that back yet. */
		this.is_back = !saved;
	}

	/** @returns {Saved} */
	out() {
		const [anchor, caret] = this.kept ?? [0, 0];
		return { content: this.on.text, anchor, caret, affinity: "down", done: [], undone: [] };
	}

	/**
	 * Remembers what is selected in the element, for out().
	 * @param {HTMLInputElement | HTMLTextAreaElement} node
	 */
	note({ value, selectionStart, selectionEnd, selectionDirection }) {
		/** @param {number | null} at in UTF-16; a window counts the bytes of UTF-8 */
		const bytes = (at) => new TextEncoder().encode(value.slice(0, at ?? 0)).length;
		const from = bytes(selectionStart), to = bytes(selectionEnd);
		this.kept = selectionDirection === "backward" ? [to, from] : [from, to];
	}

	/**
	 * Selects in the element what was selected when it was noted.
	 * @param {HTMLInputElement | HTMLTextAreaElement} node
	 */
	select_again(node) {
		if (this.is_back || !this.kept) return;
		this.is_back = true;
		const bytes = new TextEncoder().encode(node.value);
		const [anchor, caret] = this.kept.map((at) => new TextDecoder().decode(bytes.slice(0, at)).length);
		if (anchor === undefined || caret === undefined) return;
		node.setSelectionRange(Math.min(anchor, caret), Math.max(anchor, caret), caret < anchor ? "backward" : "forward");
	}

	/**
	 * In bytes, as in a window. Whether both are places in the text.
	 * @param {number} anchor
	 * @param {number} caret
	 */
	select(anchor, caret) {
		const bytes = new TextEncoder().encode(this.on.text);
		if (![anchor, caret].every((at) => Number.isInteger(at) && at >= 0 && at <= bytes.length && ((bytes[at] ?? 0) & 0xc0) !== 0x80)) return false;
		this.kept = [anchor, caret];
		this.is_back = false;
		return true;
	}

	/** @returns {[number, number]} */
	selection() {
		return this.kept ?? [0, 0];
	}

	/** What is selected, for the clipboard; cut: it's removed from the text if it can be changed. @param {boolean} cut */
	lift(cut) {
		const [anchor, caret] = this.selection(), from = Math.min(anchor, caret), to = Math.max(anchor, caret);
		if (from === to) return undefined;
		const bytes = new TextEncoder().encode(this.on.text), decoder = new TextDecoder(), text = decoder.decode(bytes.slice(from, to));
		if (cut && this.#can_change) {
			this.replace_with(decoder.decode(bytes.slice(0, from)) + decoder.decode(bytes.slice(to)));
			this.select(from, from);
			// The browser can only undo what is done while it has the focus (page/native.js).
			this.ask();
		}
		return text;
	}

	/** @param {string} text */
	replace_with(text) {
		if (text === this.on.text) return;
		this.on.set_text(text);
		this.touched();
	}

	/** @param {string} version */
	become(version) {
		this.replace_with(version);
	}

	/** Where it is scrolled to: the element keeps that itself. */
	top() {
		return undefined;
	}

	/** Undoing is the browser's. @param {boolean} _is_forth */
	can_step(_is_forth) {
		return false;
	}

	/** @param {boolean} _is_forth */
	step(_is_forth) {
		return false;
	}
	/** Nothing before this can be taken back. */
	start_over() {}

	text() {
		this.#changes.read("");
		return this.on.text;
	}

	/** In bytes, as in a window. */
	size() {
		return new TextEncoder().encode(this.on.text).length;
	}

	has_lines() {
		return this.#has_lines;
	}

	/** @param {Options} options */
	adopt(options) {
		this.#changed = options.changed;
		if (options.can_change !== undefined) this.let_change(options.can_change);
	}

	/** Whether a person can. */
	can_change() {
		this.#changes.read("");
		return this.#can_change;
	}

	/** @param {boolean} so */
	let_change(so) {
		if (this.#can_change === so) return;
		this.#can_change = so;
		this.touched();
	}

	/** What says what stands where in the text (page/colored.js). @param {import("../colored.js").Colored | undefined} colored */
	color(colored) {
		this.coloring = colored;
		this.#changes.wrote("");
	}

	/** @param {import("../helped.js").Helping | undefined} helping */
	help_with(helping) {
		this.helping = helping;
		this.#changes.wrote("");
	}

	/** Shows what is different from another text, also while it's edited. @param {string | undefined} base */
	compare(base) {
		this.#base = base;
		this.#changes.wrote("");
	}
	/** @returns {Difference | undefined} */
	difference() {
		const text = this.text(), base = this.#base;
		if (base === undefined) return this.#difference = undefined;
		if (this.#difference?.base !== base || this.#difference.text !== text) this.#difference = { base, text, is: difference(base, text) };
		return this.#difference.is;
	}
	/** All of them are beside the text (in_page/bar.lua), beginning with the first. */
	go_to_change() {}
	/** Indenting is only there in windows so far. @param {Code} code */
	write_as(code) {
		this.code = code;
	}

	/** How what the text defines is found. @param {(told: (marks: Mark[]) => void) => (() => void) | undefined} read */
	outlines_by(read) {
		this.outline = read;
	}

	/**
	 * As in a window, for marks in the order of the text.
	 * @param {Mark[]} marks
	 * @param {number} most
	 */
	spots(marks, most) {
		const bytes = new TextEncoder().encode(this.on.text), decoder = new TextDecoder();
		let at = 0, line = 1;
		return marks.map(({ from_byte, to_byte }) => {
			for (; at < from_byte; at++) if (bytes[at] === 10) line++;
			const text = decoder.decode(bytes.slice(from_byte, Math.min(to_byte, from_byte + most))).trimEnd();
			return { line, place: { from_byte, to_byte: from_byte + new TextEncoder().encode(text).length, text } };
		});
	}

	/** Selects it, and has it seen. @param {Place} place */
	show_place({ from_byte, to_byte }) {
		if (!this.select(from_byte, to_byte)) return;
		this.is_sought = true;
		this.ask();
	}

	version() {
		return this.on.text;
	}
	/** @param {string} version */
	is_at(version) {
		return this.on.text === version;
	}
	/** @param {string} _version */
	share(_version) {}
	/** @param {string} _version */
	know(_version) {}

	/** Whoever does something to `on` calls it afterwards. */
	touched() {
		this.#changes.wrote("");
		const { text } = this.on;
		if (text === this.before) return;
		this.before = text;
		this.on.heard?.("typed", undefined);
		this.#changed?.(() => text);
	}

	ask() {
		this.asks = true;
		this.touched();
	}
}
