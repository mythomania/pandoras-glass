// The text of a field in a page. Typing, the caret, taking back and copying are the browser's; this knows only what the text is
// and what is wanted of the element. In a page it stands for lua/ui/field.lua.
import { Changes } from "../things/changes.js";

/**
 * As the window keeps it. Taking back is the browser's, so there is nothing of it here.
 * @typedef {object} Saved
 * @property {string} text
 * @property {number} anchor
 * @property {number} caret
 * @property {string} affinity
 * @property {never[]} done
 * @property {never[]} undone
 */

/**
 * now_ms: only a window has a use for it.
 * @typedef {object} Options
 * @property {() => number} [now_ms]
 * @property {string | undefined} [text]
 * @property {boolean} [multiline]
 * @property {((text: string) => void) | undefined} [changed] told of another text, but not of the one that it begins with
 */

export class Field {
	#changes = new Changes();
	#has_lines;
	#changed;

	/**
	 * @param {Options} options
	 * @param {Saved} [saved]
	 */
	constructor(options, saved) {
		this.#has_lines = options.multiline ?? false;
		this.#changed = options.changed;
		/** It wants the focus; until it has it. */
		this.asks = false;
		this.on = {
			text: saved?.text ?? options.text ?? "",
			/** All of it is to be selected when it gets the focus. */
			is_selected: false,
			select_all() {
				this.is_selected = true;
			},
			/** @param {string} text */
			set_text(text) {
				this.text = text;
			},
		};
		this.before = this.on.text;
	}

	/** @returns {Saved} */
	out() {
		return { text: this.on.text, anchor: 0, caret: 0, affinity: "down", done: [], undone: [] };
	}

	text() {
		this.#changes.read("");
		return this.on.text;
	}

	has_lines() {
		return this.#has_lines;
	}

	/** @param {Options} options */
	adopt(options) {
		this.#changed = options.changed;
	}

	/** Whoever does something to `on` calls it afterwards. */
	touched() {
		this.#changes.wrote("");
		const { text } = this.on;
		if (text === this.before) return;
		this.before = text;
		this.#changed?.(text);
	}

	ask() {
		this.asks = true;
		this.touched();
	}
}
