// The text of a field in a page. Typing, the caret, taking back and copying are the browser's; this knows only what the text is
// and what is wanted of the element. In a page it stands for lua/ui/field.lua, and lua/annotated_lua/javascript/stands_in.lua holds it to that.
import { Changes } from "../things/changes.js";
import { difference } from "../differences.js";
/** @import { Difference, Region } from "../differences.js" */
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

/** blocks: indenting by them is only there in windows. @typedef {{ line?: string | undefined, around?: string[] | undefined, indent?: string | undefined, blocks?: unknown }} Code */
/** @typedef {{ from_byte: number, to_byte: number, text: string }} Place */
/** @typedef {{ place: Place, line: number }} Spot */
/** @typedef {(told: (marks: Mark[]) => void) => (() => void) | undefined} Outline */
/** A part of the text that is one thing, in bytes. @typedef {{ from: number, colon: number, to: number }} Token */
/** @typedef {{ between: (from: number, to: number) => Token[] }} Tokens */

const encoder = new TextEncoder(), decoder = new TextDecoder();
/** The bytes of the text that was asked for last. @type {{ text: string, bytes: Uint8Array }} */
let encoded = { text: "", bytes: new Uint8Array() };
/** @param {string} text */
function bytes_of(text) {
	if (encoded.text !== text) encoded = { text, bytes: encoder.encode(text) };
	return encoded.bytes;
}

/**
 * What a field has as `on`: in a window lua/text/edit.lua's Text, of which this has what code that a page gets uses. Places are bytes
 * of UTF-8, as there. The steps that can be taken back are the browser's, so it has none.
 */
class Text {
	/** What all fields that show the same text have of it. @type {{ text: string }} */
	#shared;

	/**
	 * @param {string} text
	 * @param {boolean} multiline
	 * @param {Text | undefined} beside another one, whose text this is, too
	 */
	constructor(text, multiline, beside) {
		this.#shared = beside ? beside.#shared : { text };
		this.multiline = multiline;
		/** All of it is to be selected when it gets the focus. */
		this.is_selected = false;
		/** For whom keeps what is typed. @type {((how: string, edit: undefined) => void) | undefined} */
		this.heard = undefined;
		/** Told of a step that can't be taken back: never here. @type {((is_forth: boolean) => void) | undefined} */
		this.stuck = undefined;
		/** @type {Edit[]} */
		this.done = [];
		/** @type {Edit[]} */
		this.undone = [];
		/** What was selected when the element was asked the last time (Field.note). */
		this.anchor = 0;
		this.caret = 0;
	}

	get text() {
		return this.#shared.text;
	}
	set text(text) {
		this.#shared.text = text;
	}

	select_all() {
		this.is_selected = true;
	}

	/** @param {number} from @param {number} to */
	between(from, to) {
		return decoder.decode(bytes_of(this.text).slice(from, to));
	}

	/** @returns {[number, number]} */
	selection() {
		return [this.anchor, this.caret];
	}

	/** Which edits are taken back as one is the browser's. @param {boolean} _is_on @param {boolean} _is_back */
	together(_is_on, _is_back) {}

	/** @param {string} text */
	set_text(text) {
		this.text = text;
	}

	/** @param {string} text */
	start_over(text) {
		this.text = text;
	}

	/** From now on its text is its own. */
	leave() {
		this.#shared = { text: this.#shared.text };
	}
}

export class Field {
	/** @type {boolean} */
	#has_lines;
	/** All that show this text, if several do. @type {Field[]} */
	together = [];
	/** A page shows what differs beside the text, from `difference`. @type {undefined} */
	comparison = undefined;
	/** Nothing is calculated in slices here. @type {undefined} */
	stop_marking = undefined;
	/** @type {undefined} */
	unfollow = undefined;
	/** How a window shows it. @type {undefined} */
	worn = undefined;
	/** Lines are only folded in windows. @type {undefined} */
	folding = undefined;
	/** Where a window is to be scrolled to when it's first shown; a page's element keeps its place itself. @type {unknown} */
	begins = undefined;
	#can_change;
	/** @type {string | undefined} */
	#base;
	/** The last one. @type {{ base: string, text: string, is: Difference } | undefined} */
	#difference;

	/**
	 * @param {Options} options
	 * @param {Saved | undefined} saved
	 * @param {Field} [beside] another field, whose text this one shows, too
	 */
	constructor(options, saved, beside) {
		this.#has_lines = beside ? beside.has_lines() : options.multiline ?? false;
		this.#can_change = options.can_change ?? true;
		this.changes = new Changes();
		this.changed = options.changed;
		this.on = new Text(saved?.content ?? options.content ?? options.text ?? "", this.#has_lines, beside?.on);
		if (beside) this.together = beside.together;
		if (beside && this.together.length === 0) this.together.push(beside);
		if (beside) this.together.push(this);
		/** @type {import("../colored.js").Colored | undefined} */
		this.coloring = undefined;
		/** @type {Outline | undefined} */
		this.outline = undefined;
		/** What is selected is to be scrolled to (page/edited.js). */
		this.sought = false;
		/** Nothing if it isn't code. @type {Code | undefined} */
		this.code = undefined;
		/** What says what is wrong in the text and how it goes on. @type {import("../helped.js").Helping | undefined} */
		this.help = undefined;
		/** Begins editing where it can't be changed, and returns whether it has: for a double click. @type {(() => boolean) | undefined} */
		this.opens = undefined;
		/** Opens the search bar for it, where there is one. @type {((what: string) => void) | undefined} */
		this.finds = undefined;
		/** It wants the focus; until it has it. */
		this.asks = false;
		/** The parts of the text that are each one thing (mark_tokens). @type {Tokens | undefined} */
		this.tokens = undefined;
		/** What differs from the text of mark_changes, in lines as page/differences.js counts them. @type {{ readonly regions: Region[] } | undefined} */
		this.marks = undefined;
		/** Another number after each change of the text, and of what is around its letters. */
		this.stamp = 0;
		this.color_stamp = 0;
		this.before = this.on.text;
		if (saved) [this.on.anchor, this.on.caret] = [saved.anchor, saved.caret];
		/** Whether the element has got back what was selected when it was noted. */
		this.is_back = !saved;
	}

	/** This one isn't shown any more. */
	leave() {
		this.on.leave();
		const at = this.together.indexOf(this);
		if (at >= 0) this.together.splice(at, 1);
		this.together = [];
	}

	/** @returns {Saved} */
	out() {
		const [anchor, caret] = this.on.selection();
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
		[this.on.anchor, this.on.caret] = selectionDirection === "backward" ? [to, from] : [from, to];
	}

	/**
	 * Selects in the element what was selected when it was noted.
	 * @param {HTMLInputElement | HTMLTextAreaElement} node
	 */
	select_again(node) {
		if (this.is_back) return;
		this.is_back = true;
		const bytes = new TextEncoder().encode(node.value);
		const [anchor, caret] = this.on.selection().map((at) => new TextDecoder().decode(bytes.slice(0, at)).length);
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
		[this.on.anchor, this.on.caret] = [anchor, caret];
		this.is_back = false;
		return true;
	}

	/** Has the caret seen once the field is shown, although it hasn't the focus. */
	show_caret() {
		this.sought = true;
		this.touched();
	}

	/** @returns {[number, number]} */
	selection() {
		return this.on.selection();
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

	text() {
		this.changes.read("");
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
		this.changed = options.changed;
		if (options.can_change !== undefined) this.let_change(options.can_change);
	}

	/** Whether a person can. */
	can_change() {
		this.changes.read("");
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
		this.recolored();
	}

	/** A number that is another one when only what is around the letters has changed. */
	colored() {
		this.changes.read("");
		return this.color_stamp;
	}

	/** What is around its letters is shown anew. */
	recolored() {
		this.color_stamp++;
		this.changes.wrote("");
	}

	/** A number that is another one after each edit. */
	shown() {
		this.changes.read("");
		return this.stamp;
	}

	/** @param {import("../helped.js").Helping | undefined} help */
	help_with(help) {
		this.help = help;
		this.changes.wrote("");
	}

	/**
	 * Shows what is different from another text, also while it's edited.
	 * @param {string | undefined} base
	 * @param {unknown} [_how] a page compares exactly
	 * @param {unknown} [_colored] the colors of the base, which a page doesn't show
	 */
	compare(base, _how, _colored) {
		this.#base = base;
		this.changes.wrote("");
	}

	/**
	 * Notes which lines differ from this text, also while it's edited.
	 * @param {string | undefined} base
	 * @param {(run: () => void) => void} _later it's calculated when it is asked for
	 */
	mark_changes(base, _later) {
		/** @type {{ text: string, regions: Region[] } | undefined} */
		let last;
		const on = this.on;
		if (base === undefined) this.marks = undefined;
		else {
			this.marks = {
				get regions() {
					if (last?.text !== on.text) last = { text: on.text, regions: difference(base, on.text).regions };
					return last.regions;
				},
			};
		}
		this.recolored();
	}

	/**
	 * Puts the text in place of these bytes, with the caret behind it. Returns whether it could.
	 * @param {number} from
	 * @param {number} to
	 * @param {string} text
	 */
	replace(from, to, text) {
		const bytes = bytes_of(this.on.text);
		if (!this.#can_change || from < 0 || to < from || to > bytes.length) return false;
		this.on.set_text(decoder.decode(bytes.slice(0, from)) + text + decoder.decode(bytes.slice(to)));
		const after = from + encoder.encode(text).length;
		[this.on.anchor, this.on.caret] = [after, after];
		this.is_back = false;
		this.touched();
		return true;
	}

	/**
	 * How the parts of the text are found that are each one thing, such as a condition of a search. They are read again for another text.
	 * @param {((text: string) => Token[]) | undefined} read
	 */
	mark_tokens(read) {
		/** @type {{ text: string, tokens: Token[] } | undefined} */
		let last;
		const on = this.on;
		if (!read) this.tokens = undefined;
		else {
			this.tokens = {
				between(from, to) {
					if (last?.text !== on.text) last = { text: on.text, tokens: read(on.text) };
					return last.tokens.filter((one) => one.from <= to && one.to >= from);
				},
			};
		}
		this.recolored();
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

	/** How what the text defines is found. @param {Outline} read */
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
		this.sought = true;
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

	#touched_alone() {
		this.stamp++;
		this.changes.wrote("");
		const { text } = this.on;
		if (text === this.before) return;
		this.before = text;
		this.on.heard?.("typed", undefined);
		this.changed?.(() => text);
	}

	/** Whoever does something to `on` calls it afterwards. The others that show the text learn of it, too. */
	touched() {
		this.#touched_alone();
		for (const one of this.together.filter((one) => one !== this && one.on.text !== one.before)) one.#touched_alone();
	}

	ask() {
		this.asks = true;
		this.touched();
	}
}
