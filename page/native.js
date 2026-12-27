// What in_page/showing.lua needs of the browser that Lua has no words for: positions in UTF-16, functions that only some browsers have, and what is written for fields in JavaScript.
import { ColoredTexts } from "./colored.js";
import { EditedTexts } from "./edited.js";
import { HelpedTexts } from "./helped.js";
import { Over } from "./drawings/over.js";
/** @import { Field } from "./ui/field.js" */
/** @import { Thing } from "./ui/things.js" */

/** @typedef {HTMLInputElement | HTMLTextAreaElement} Text */

/**
 * Gives a field another text, which the browser can take back.
 * @param {Text} node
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

export const native = {
	write,
	put(/** @type {Element} */ parent, /** @type {Element} */ node, /** @type {Element | undefined} */ before) {
		// So that what it has loaded, and who has the focus in it, stays.
		if (parent.isConnected && node.isConnected && "moveBefore" in parent) /** @type {any} */ (parent).moveBefore(node, before ?? null);
		else parent.insertBefore(node, before ?? null);
	},
	when_idle: typeof requestIdleCallback === "function" ? (/** @type {() => void} */ work) => void requestIdleCallback(work) : (/** @type {() => void} */ work) => void setTimeout(work, 50),
	coalesced: (/** @type {PointerEvent} */ e) => e.getCoalescedEvents?.().slice(0, -1) ?? [],
	draw_over(/** @type {Element} */ svg, /** @type {{ draw: any }} */ over, /** @type {number} */ w, /** @type {number} */ h, /** @type {unknown} */ seen) {
		const list = new Over();
		over.draw(list, w, h, undefined, { seen, scale: devicePixelRatio });
		list.put(svg);
	},
	texts(/** @type {AbortSignal} */ signal) {
		const edited = new EditedTexts(), colored = new ColoredTexts(), helped = new HelpedTexts(signal);
		signal.addEventListener("abort", () => {
			edited.close();
			colored.close();
		});
		return (/** @type {{ node: HTMLElement, thing: Thing }[]} */ all) => {
			edited.update(all.flatMap(({ node, thing }) => node instanceof HTMLTextAreaElement && thing.kind === "field" && thing.shows ? [{ node, field: thing.field, shows: thing.shows, numbers: thing.numbers === true }] : []));
			colored.update(all.flatMap(({ node, thing }) => {
				const coloring = node instanceof HTMLInputElement ? undefined : thing.kind === "field" ? thing.field.coloring : thing.kind === "text" ? thing.coloring : undefined;
				return coloring ? [{ node, coloring }] : [];
			}));
			helped.update(all.flatMap(({ node, thing }) => {
				const helping = node instanceof HTMLTextAreaElement && thing.kind === "field" ? thing.field.helping : undefined;
				return helping ? [{ node: /** @type {HTMLTextAreaElement} */ (node), helping }] : [];
			}));
		};
	},
	select_again: (/** @type {Text} */ node, /** @type {Field} */ field) => field.select_again(node),
	note: (/** @type {Text} */ node, /** @type {Field} */ field) => field.note(node),
	take_focus(/** @type {Text} */ node, /** @type {Field} */ field) {
		node.focus();
		if (field.on.is_selected) node.select();
		field.on.is_selected = false;
	},
	typed(/** @type {Text} */ node, /** @type {Field} */ field) {
		field.on.text = node.value;
		field.touched();
	},
};

/** @type {WeakMap<object, object>} */
const larges = new WeakMap();
/** A picture as in_page/tiles.lua takes it; the same one for the same. @param {any} of as web/pictures.js has it: in tiles, or a part of one that the browser has as a file */
export function large_of(of) {
	if (!of) return undefined;
	let known = larges.get(of);
	if (!known) larges.set(of, known = { width: of.width, height: of.height, part: of.part, changes: of.changes, tiles: of.address === undefined ? of : undefined, address: of.address });
	return known;
}
