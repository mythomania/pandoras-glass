// The plates of a field's tokens (ui/text_field.js, mark_tokens), as lua/ui/element_tree.lua draws them in a window: one under each token, and one more under its name.
// A browser draws nothing between a field and its letters, so the same text lies over the field, invisible but for the plates. Those have the color of the
// letters and are mostly transparent, so over the letters they look as under them.
import { keep_as_guest, lay_over, places_in, put_behind } from "./colored.js";
/** @import { Tokens } from "./ui/text_field.js" */

/** @typedef {HTMLInputElement | HTMLTextAreaElement} Field */

/** The plate and its line are lua/ui/code_colors.lua's `token`: the ink at 0x1c and 0x48 of 0xff. One pixel beyond the letters and corners of 4, as in lua/ui/element_tree.lua. */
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
	/** What the plates were made of: the text, and where the tokens are in it. */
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
		// A field of one line tells nobody when its text moves aside, so it's asked after all that can move it.
		for (const name of /** @type {const} */ (["scroll", "input", "keyup", "pointerup", "select", "focus", "blur"])) node.addEventListener(name, this.#moved, { passive: true });
		this.#sizes.observe(node);
	}

	/** @param {Tokens} tokens */
	update(tokens) {
		const node = this.#node, text = node.value;
		put_behind(/** @type {HTMLTextAreaElement} */ (node), this.#over);
		const all = tokens.list_tokens_in_range(0, new TextEncoder().encode(text).length);
		const made = JSON.stringify([text, all.map((one) => [one.start_byte, one.colon, one.end_byte])]);
		if (made !== this.#made) {
			this.#made = made;
			const place = places_in(text), parts = [];
			let at = 0;
			for (const one of all) {
				const from = place(one.start_byte), colon = place(one.colon), to = place(one.end_byte);
				// One that begins before the end of the last isn't shown: the letters can't be there twice.
				if (from < at || colon < from || to < colon) continue;
				const plate = document.createElement("span"), name = document.createElement("span");
				plate.className = "token";
				name.className = "token_name";
				name.textContent = text.slice(from, colon);
				plate.append(name, text.slice(colon, to));
				parts.push(text.slice(at, from), plate);
				at = to;
			}
			// Otherwise a line break at the end would have no line of its own, as it has one in a field.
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
		// A field of one line says that its blanks collapse, and keeps them.
		if (node instanceof HTMLInputElement) over.style.whiteSpace = "pre";
		over.style.setProperty("--ink", getComputedStyle(node).color);
		this.#follow();
	}

	#follow() {
		this.#over.scrollTop = this.#node.scrollTop;
		this.#over.scrollLeft = this.#node.scrollLeft;
	}
}

/** Those of one page. */
export class TokenedTexts {
	/** @type {Map<Field, TokenedField>} */
	#all = new Map();

	/** @param {{ node: Field, tokens: Tokens }[]} fields all that have tokens now */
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
