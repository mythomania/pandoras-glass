// Draws the tokens of text fields (set_token_reader in page/ui/text_field.js) as boxes, with a second box around the name of each. In a window,
// lua/ui/element_tree.lua draws them. A page can't draw between a field and its text, so an element with the same, invisible text covers
// the field and has the boxes. These have the color of the text and are mostly transparent, so they look the same as behind it.
import { keep_as_guest, lay_over, places_in, put_behind } from "./colored.js";
/** @import { Tokens } from "./ui/text_field.js" */

/** @typedef {HTMLInputElement | HTMLTextAreaElement} Field */

/**
 * The opacities 11% and 28% are 0x1c and 0x48 of `token` in lua/ui/code_colors.lua. The margin of 1px and the corners of 4px are those of
 * lua/ui/element_tree.lua.
 */
const SHEET = new CSSStyleSheet();
SHEET.replaceSync(`
.tokened_text {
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
	color: transparent;
	/* The halo that letters have here would lie over the field's own. */
	text-shadow: none;
}
.tokened_text.one_line { display: flex; align-items: center; white-space: pre; }
.tokened_text.one_line > span { flex: none; }
.tokened_text .token {
	margin: 0 -1px;
	padding: 0 1px;
	border-radius: 4px;
	background: color-mix(in srgb, var(--ink) 11%, transparent);
	box-shadow: inset 0 0 0 1px color-mix(in srgb, var(--ink) 28%, transparent);
}
.tokened_text .token_name {
	margin-left: -1px;
	padding-left: 1px;
	border-radius: 4px;
	background: color-mix(in srgb, var(--ink) 11%, transparent);
}
@media (forced-colors: active) {
	.tokened_text { display: none; }
}
`);
document.adoptedStyleSheets.push(SHEET);

class TokenedField {
	#node;
	#over = document.createElement("div");
	#line = document.createElement("span");
	/** The text and tokens that the current content was made from, as JSON. */
	#made = "";
	#sizes = new ResizeObserver(() => this.#place());
	#moved = () => this.#follow();

	/** @param {Field} node */
	constructor(node) {
		this.#node = node;
		this.#over.className = node instanceof HTMLInputElement ? "tokened_text one_line" : "tokened_text";
		this.#over.ariaHidden = "true";
		this.#over.inert = true;
		this.#over.append(this.#line);
		keep_as_guest(this.#over);
		// A one-line field has no event for scrolling sideways, so check after all events that can scroll it.
		for (const name of /** @type {const} */ (["scroll", "input", "keyup", "pointerup", "select", "focus", "blur"])) node.addEventListener(name, this.#moved, { passive: true });
		this.#sizes.observe(node);
	}

	/** @param {Tokens} tokens */
	update(tokens) {
		const node = this.#node, text = node.value;
		put_behind(/** @type {HTMLTextAreaElement} */ (node), this.#over);
		const all = tokens.list_tokens_in_range(0, new TextEncoder().encode(text).length);
		const made = JSON.stringify([text, all.map((one) => [one.start_byte, one.name_end_byte, one.end_byte])]);
		if (made !== this.#made) {
			this.#made = made;
			const place = places_in(text), parts = [];
			let at = 0;
			for (const one of all) {
				const from = place(one.start_byte), name_end = place(one.name_end_byte), to = place(one.end_byte);
				// Skip a token that overlaps the previous one, because each character can only be there once.
				if (from < at || name_end < from || to < name_end) continue;
				const plate = document.createElement("span"), name = document.createElement("span");
				plate.className = "token";
				name.className = "token_name";
				name.textContent = text.slice(from, name_end);
				plate.append(name, text.slice(name_end, to));
				parts.push(text.slice(at, from), plate);
				at = to;
			}
			// A `pre-wrap` element doesn't show an empty line after a line break at the end, but a field does. The zero-width space adds
			// it.
			this.#line.replaceChildren(...parts, text.slice(at), "\u200b");
		}
		this.#place();
	}

	close() {
		this.#sizes.disconnect();
		this.#over.remove();
		for (const name of ["scroll", "input", "keyup", "pointerup", "select", "focus", "blur"]) this.#node.removeEventListener(name, this.#moved);
	}

	#place() {
		const node = this.#node, over = this.#over;
		if (!node.isConnected) return;
		lay_over(/** @type {HTMLTextAreaElement} */ (node), over);
		// The computed white-space of a one-line field says that spaces collapse, but the field keeps them.
		if (node instanceof HTMLInputElement) over.style.whiteSpace = "pre";
		over.style.setProperty("--ink", getComputedStyle(node).color);
		this.#follow();
	}

	#follow() {
		this.#over.scrollTop = this.#node.scrollTop;
		this.#over.scrollLeft = this.#node.scrollLeft;
	}
}

/** All fields of a page that have tokens. */
export class TokenedTexts {
	/** @type {Map<Field, TokenedField>} */
	#all = new Map();

	/** @param {{ node: Field, tokens: Tokens }[]} fields All current ones. The others are closed. */
	update(fields) {
		const wanted = new Map(fields.map(({ node, tokens }) => [node, tokens]));
		for (const [node, one] of this.#all) {
			if (wanted.has(node)) continue;
			one.close();
			this.#all.delete(node);
		}
		for (const [node, tokens] of wanted) {
			const one = this.#all.get(node) ?? new TokenedField(node);
			this.#all.set(node, one);
			one.update(tokens);
		}
	}

	close() {
		for (const one of this.#all.values()) one.close();
		this.#all.clear();
	}
}
