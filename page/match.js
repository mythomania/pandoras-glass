// Brings the elements of the page up to date with what ui/markup.js says is to be there. It changes only what is different, so
// a field keeps its caret, and elements that came as HTML are taken over as they are.
/** @import { Element as Wanted, Piece, From } from "./ui/markup.js" */

/** @type {WeakMap<Element, Wanted>} */
const made = new WeakMap();

/** Elements that somebody else has put between those of the page, and removes again. @type {WeakSet<Element>} */
export const guests = new WeakSet();
/** That one, or the next that isn't a guest. @param {Element | null} node */
function own(node) {
	while (node && guests.has(node)) node = node.nextElementSibling;
	return node;
}

/**
 * What the innermost element from node on was made from, and that element.
 * @param {EventTarget | null} node
 * @returns {{ node: Element, from: From } | undefined}
 */
export function origin(node) {
	for (let one = node instanceof Element ? node : null; one; one = one.parentElement) {
		const from = made.get(one)?.from;
		if (from) return { node: one, from };
	}
	return undefined;
}

/**
 * The focus leaves it.
 * @param {Element} node
 */
export function leave(node) {
	if (!made.get(node)?.attributes.some(([name]) => name === "disabled")) return;
	node.removeAttribute("aria-disabled");
	node.setAttribute("disabled", "");
}

/** @param {Wanted} piece */
function create(piece) {
	const node = piece.tag === "svg" ? document.createElementNS("http://www.w3.org/2000/svg", "svg") : document.createElement(piece.tag);
	match(node, piece);
	return node;
}

/**
 * Gives a field another text. Setting its value would discard what the browser can undo there, which is only possible to avoid while it has the focus.
 * @param {HTMLInputElement | HTMLTextAreaElement} node
 * @param {string} text
 */
function write(node, text) {
	if (node instanceof HTMLTextAreaElement && node.ownerDocument.activeElement === node && !node.disabled && !node.readOnly) {
		const before = node.value, most = Math.min(before.length, text.length);
		let from = 0, same = 0;
		while (from < most && before[from] === text[from]) from++;
		// Never within a surrogate pair.
		if (/[\uD800-\uDBFF]/.test(before[from - 1] ?? "")) from--;
		while (same < most - from && before[before.length - 1 - same] === text[text.length - 1 - same]) same++;
		if (/[\uDC00-\uDFFF]/.test(before[before.length - same] ?? "")) same--;
		const to = before.length - same, inserted = text.slice(from, text.length - same), top = node.scrollTop;
		const { selectionStart, selectionEnd, selectionDirection } = node;
		/** The place in the new text. @param {number} at */
		const moved = (at) => at <= from ? at : at >= to ? at + text.length - before.length : from + inserted.length;
		/** Nobody has typed this. @param {Event} e */
		const hush = (e) => e.stopImmediatePropagation();
		addEventListener("input", hush, { capture: true });
		addEventListener("beforeinput", hush, { capture: true });
		node.setSelectionRange(from, to);
		document.execCommand(inserted === "" ? "delete" : "insertText", false, inserted);
		removeEventListener("input", hush, { capture: true });
		removeEventListener("beforeinput", hush, { capture: true });
		node.setSelectionRange(moved(selectionStart), moved(selectionEnd), selectionDirection);
		node.scrollTop = top;
	}
	if (node.value !== text) node.value = text;
}

/**
 * What the person can change is said by properties; the attributes are only what it begins with.
 * @param {Element} node
 * @param {From | undefined} from
 */
function set_state(node, from) {
	if (from?.is === "one" && node instanceof HTMLInputElement) node.checked = from.key === from.of.value;
	if (from?.is !== "thing") return;
	const { thing } = from;
	if (thing.kind === "field" && (node instanceof HTMLInputElement || node instanceof HTMLTextAreaElement)) {
		const text = thing.field.text();
		if (node.value !== text) {
			// It would get the focus right after this.
			if (thing.field.asks) node.focus({ preventScroll: true });
			write(node, text);
		}
	} else if (thing.kind === "check" && node instanceof HTMLInputElement) {
		node.checked = thing.checked === "true";
		node.indeterminate = thing.checked === "mixed";
	} else if (thing.kind === "one_of" && node instanceof HTMLSelectElement) {
		node.value = thing.value ?? "";
	}
}

/**
 * @param {Element} node
 * @param {Wanted} piece
 */
export function match(node, piece) {
	const before = made.get(node);
	made.set(node, piece);
	const wanted = new Map(piece.attributes);
	// One that can't be pressed any more keeps the focus as long as the person leaves it there, as in a window.
	if (wanted.has("disabled") && node === document.activeElement && !node.hasAttribute("disabled")) {
		wanted.delete("disabled");
		wanted.set("aria-disabled", "true");
	} else if (!wanted.has("aria-disabled")) node.removeAttribute("aria-disabled");
	// Whether a dialog is open is said by showModal() and close().
	// And how large a plane is shown, by planes.js.
	const is_own = (/** @type {string} */ name) => (piece.tag === "dialog" && name === "open") || (piece.tag === "figure" && name === "style");
	for (const name of before ? before.attributes.map(([name]) => name) : node.getAttributeNames()) {
		if (!wanted.has(name) && !is_own(name)) node.removeAttribute(name);
	}
	for (const [name, value] of wanted) {
		if (node.getAttribute(name) === value || is_own(name)) continue;
		// A page can forbid the attribute (CSP), but not this; and the browser writes it in a way of its own.
		if (name !== "style") node.setAttribute(name, value);
		else if (node instanceof HTMLElement && before?.attributes.find(([one]) => one === name)?.[1] !== value) node.style.cssText = value;
	}
	// A text is always alone.
	const first = piece.children[0];
	if (first?.kind === "words") {
		// Of a textarea, that is only what it begins with; a change of it would be one of the text, which nobody could undo.
		if (node.textContent !== first.text && !(before && node instanceof HTMLTextAreaElement)) node.textContent = first.text;
	} else {
		if (before?.children[0]?.kind === "words" && !(node instanceof HTMLTextAreaElement)) node.replaceChildren();
		// The lines of a table are those of rows.js, the tiles of a picture those of tiles.js, what is in an SVG that of planes.js, and what is in a document whose surface put it there (drawn.js).
		if (piece.tag === "picture" || piece.tag === "svg" || (piece.from?.is === "thing" && piece.from.thing.kind === "document")) return;
		const is_table = piece.from?.is === "thing" && piece.from.thing.kind === "table";
		match_all(node, is_table ? piece.children.slice(0, 1) : piece.children, is_table ? node.children[1] : null);
	}
	set_state(node, piece.from);
}

/**
 * The children of parent, up to the one that they end before.
 * @param {Element} parent
 * @param {Piece[]} pieces
 * @param {Element | null} [end]
 */
export function match_all(parent, pieces, end = null) {
	let next = own(parent.firstElementChild);
	for (const piece of pieces) {
		if (piece.kind === "words") throw new Error("a text stands beside elements");
		const id = piece.attributes.find(([name]) => name === "id")?.[1];
		const known = next !== end && next?.id === (id ?? "") ? next : id !== undefined ? document.getElementById(id) : null;
		const node = known?.localName === piece.tag ? known : create(piece);
		if (node === next) next = own(next.nextElementSibling);
		else if (node === known && parent.isConnected && "moveBefore" in parent) parent.moveBefore(node, next);
		else parent.insertBefore(node, next);
		if (node === known) match(node, piece);
	}
	while (next && next !== end) {
		const gone = next;
		next = own(next.nextElementSibling);
		gone.remove();
	}
}
