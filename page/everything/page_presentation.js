// How the windows of things are shown in a page (lua/everything/presentation.lua): each is an `article`, and lua/window/stack.lua says where. Where two don't fit beside each other, the
// active one fills the page, which the browser then scrolls as any other.
//
// What is said about a thing, its menu and its other controls are in a bar at the top of its window, as there is no room beside it, and a finger points at nothing without pressing it.
import * as bindings from "../ui/bindings.js";
import * as looks from "../ui/looks.js";
import { put_fonts } from "./fonts.js";
import * as selections from "../window/selections.js";
import * as stacks from "../window/stack.js";
import { FILES, given_files, given_of } from "../window/transfer.js";
import { key_of, show } from "../show.js";
import { sheets } from "../sheets.js";
/** @import { Item as MarkingItem } from "../ui/marking.js" */
/** @import { Item, Page, Thing } from "../ui/things.js" */
/** @import { Sheet } from "../ui/looks.js" */
/** @import { Given, Offered } from "../window/selections.js" */
/** @import { Seen } from "./seen.js" */
/** @import { Bound } from "../ui/bindings.js" */
/** @import { Options, PaletteOptions, PaletteWindow, Presentation, Window } from "./presentation.js" */

/** Logical pixels: how far outside a window it's still resized; how far a pointer moves before it is a drag (as in planes.js); the size of new windows. */
const EDGE = 10, SLOP = 4, FIRST_W = 640, FIRST_H = 480;
/** Of what is behind a window or the command palette. */
const BLUR = "blur(16px)";

const OWN = new CSSStyleSheet();
OWN.replaceSync(`
body { min-height: 100dvh; }
article[hidden] { display: none !important; }
article:focus { outline: none; }
/* The text of the window itself: there, the caret says enough. */
article > main > textarea:focus, article > section > textarea:focus { outline: none; }
.bar > nav { flex: 1 1 auto; }
.bar_above { text-decoration: underline color-mix(in srgb, currentcolor 40%, transparent); text-underline-offset: .2em; }
@media (pointer: coarse) {
	.bar_above, .bar_press { min-height: 44px; min-width: 44px; align-content: center; }
}
.desk > article { min-height: 100dvh; align-content: start; }
.desk.overlaps {
	position: fixed;
	inset: 0;
	overflow: hidden;

	> article {
		position: absolute;
		min-height: 0;
		overflow: auto;
		backdrop-filter: var(--backdrop, none);
		border: 1px solid var(--edge);
		border-radius: var(--round);
		box-shadow: 0 2px 8px rgb(0 0 0 / .25);

		&.active { box-shadow: 0 8px 32px rgb(0 0 0 / .45); }
		&.filling { border: 0; border-radius: 0; }
		> header { cursor: default; touch-action: none; user-select: none; }
	}
}
.palette {
	width: min(620px, 100vw - 16px);
	max-width: none;
	margin: 8px auto;
	padding: 0;
	border: 1px solid var(--edge);
	border-radius: var(--round);
	background: none;
	color: inherit;
	backdrop-filter: var(--backdrop, none);
	box-shadow: 0 8px 32px rgb(0 0 0 / .45);

	> article { max-height: min(440px, 100dvh - 16px); overflow: auto; }
	&::backdrop { background: rgb(0 0 0 / .25); }
}
@media (min-width: 700px) { .palette { margin-top: 15dvh; } }
@media print {
	.desk.overlaps { position: static; }
	.desk.overlaps > article { position: static; width: auto !important; height: auto !important; overflow: visible; box-shadow: none; }
}
`);
document.adoptedStyleSheets.push(OWN);

/** Undoes ui.markup's id_of for the parts of an id. @param {string} id */
const path_of = (id) => id.split("/").map((part) => part === "%" ? "" : part.replaceAll("+", " ").replaceAll(/%[0-9A-F]{2}/g, decodeURIComponent)).join("/");

/** @type {WeakMap<Sheet, Sheet>} */
const sheets_with_bar = new WeakMap();
/**
 * The look of a view, with rules for the bar above it.
 * @param {Sheet} sheet
 * @param {Seen} seen
 */
function with_bar(sheet, seen) {
	const known = sheets_with_bar.get(sheet);
	if (known) return known;
	const press = { across: 0.625, down: 0.375, round: 0.375, when: [{ hovered: true, fill: looks.color("bar_pointed", 0x20808080) }] };
	const out = looks.sheet(new Map([...sheet,
		["bar", { lay: { kind: "across", gap: 0.25 }, across: 0.5, down: 0.25 }],
		["bar_path", { lay: { kind: "across", gap: 0.25 } }],
		["bar_above", { down: 0.25, when: [{ hovered: true, solid: 0.7 }] }],
		["bar_between", { down: 0.25, solid: 0.5 }],
		["bar_name", { weight: 600, down: 0.25 }],
		["bar_line", { size: 0.875, solid: 0.75, down: 0.25 }],
		["bar_press", press],
		["bar_field", { across: 0.375, down: 0.25, round: 0.375, line: looks.color("bar_line", seen.colors.line) }],
		// Over whatever is in the window.
		["menu", sheet.get("menu") ?? { fill: looks.color("bar_menu", 0xff000000 + seen.colors.fill % 2 ** 24), line: looks.color("bar_line", seen.colors.line), round: 0.375, down: 0.25 }],
		["item", sheet.get("item") ?? { across: 0.75, down: 0.375, when: [{ active: true, fill: looks.color("bar_active", seen.colors.active) }] }],
	]));
	sheets_with_bar.set(sheet, out);
	return out;
}

/**
 * activated(id): another window is active, or none. bindings: for the command palette.
 * @typedef {{ activated: (id: string | undefined) => void, log: (message: string) => void, bindings: Bound }} Shared
 * id: another one for each window. above: the things that it's in, the outermost first, with links to them.
 * takes_files: files of this device can be added to it.
 * @typedef {{ id: string, above: () => { name: string, to: string }[], takes_files: boolean }} Named
 */

/** @param {Shared} shared */
export function presentation(shared) {
	const desk = document.createElement("main");
	desk.className = "desk";
	document.body.replaceChildren(desk);
	const stack = new stacks.Stack(innerWidth, innerHeight);
	/** @type {Map<string, { root: HTMLElement, keep: () => void, moved: () => void, was: { y: number, is_shown: boolean } }>} */
	const all = new Map();
	/** What was copied here last, as long as nothing else was. Browsers only tell what is on the clipboard when somebody pastes with their own keys or menu. @type {Offered | undefined} */
	let copied;
	/** What is being pasted right now. @type {Given | undefined} */
	let pasted;
	/** @param {Offered | undefined} offered */
	function set_copied(offered) {
		const before = copied;
		copied = offered;
		before?.ended?.(false);
	}
	for (const type of /** @type {const} */ (["copy", "cut"])) document.addEventListener(type, () => set_copied(undefined));
	// Dropped beside what takes it, a file would be opened instead of the page.
	for (const type of /** @type {const} */ (["dragover", "drop"])) document.addEventListener(type, (e) => {
		if (e.defaultPrevented || !e.dataTransfer?.types.includes(FILES)) return;
		e.preventDefault();
		e.dataTransfer.dropEffect = "none";
	});
	/** What the next window is called, as the interface for all presentations has no word for it. @type {Named | undefined} */
	let next;
	let count = 0;

	/** Has every window where the stack says it is. */
	function place() {
		const is_single = stack.is_single(), active = stack.active();
		// A window that fills the page is scrolled with it, and that place belongs to the document.
		for (const one of all.values()) if (one.was.is_shown && !desk.classList.contains("overlaps")) one.was.y = document.documentElement.scrollTop;
		desk.classList.toggle("overlaps", !is_single);
		for (const [id, { root, was }] of all) {
			const at = stack.placed(id);
			if (!at) continue;
			root.hidden = !at.is_shown;
			root.classList.toggle("active", id === active);
			root.classList.toggle("filling", at.is_filling);
			Object.assign(root.style, is_single ? { left: "", top: "", width: "", height: "", zIndex: "" }
				: { left: `${at.x}px`, top: `${at.y}px`, width: `${at.w}px`, height: `${at.h}px`, zIndex: String(at.order) });
			if (is_single && at.is_shown && !was.is_shown) document.documentElement.scrollTop = was.y;
			was.is_shown = is_single && at.is_shown;
		}
	}
	/** @param {string} id */
	function activate(id) {
		const root = all.get(id)?.root;
		if (!root) return;
		const is_other = stack.active() !== id;
		if (is_other) {
			for (const one of all.values()) one.keep();
			stack.raise(id);
			place();
			shared.activated(id);
		}
		if (!root.contains(document.activeElement)) root.focus({ preventScroll: true });
	}
	addEventListener("resize", () => {
		stack.fit(document.documentElement.clientWidth, innerHeight);
		place();
	});

	// Resizing, by what is just outside the edges, so that nothing in a window is covered ------------------------------

	/**
	 * The highest window whose edge is there, and which of its edges: -1 for the left or upper one, 1 for the others.
	 * @param {PointerEvent} e
	 */
	function edge_at({ target, clientX: x, clientY: y }) {
		if (target !== desk || stack.is_single()) return undefined;
		let found;
		for (const id of all.keys()) {
			const at = stack.placed(id);
			if (!at || at.is_filling || (found && found.at.order > at.order)) continue;
			if (x < at.x - EDGE || x > at.x + at.w + EDGE || y < at.y - EDGE || y > at.y + at.h + EDGE) continue;
			found = { id, at, across: x < at.x ? -1 : x > at.x + at.w ? 1 : 0, down: y < at.y ? -1 : y > at.y + at.h ? 1 : 0 };
		}
		return found;
	}
	/** @type {{ pointer: number, x: number, y: number, by: (dx: number, dy: number) => void, done: () => void } | undefined} */
	let held;
	desk.addEventListener("pointerdown", (e) => {
		const edge = e.button === 0 ? edge_at(e) : undefined;
		if (!edge) return;
		const { id, at, across, down } = edge;
		activate(id);
		desk.setPointerCapture(e.pointerId);
		held = { pointer: e.pointerId, x: e.clientX, y: e.clientY, by: (dx, dy) => stack.resize(id, across < 0 ? at.x + dx : at.x, down < 0 ? at.y + dy : at.y, at.w + across * dx, at.h + down * dy), done: () => all.get(id)?.moved() };
	});
	desk.addEventListener("pointermove", (e) => {
		if (held?.pointer === e.pointerId) {
			held.by(e.clientX - held.x, e.clientY - held.y);
			return place();
		}
		const edge = edge_at(e), across = edge?.across ?? 0, down = edge?.down ?? 0;
		desk.style.cursor = !edge ? "" : across && down ? across === down ? "nwse-resize" : "nesw-resize" : across ? "ew-resize" : "ns-resize";
	});
	for (const type of /** @type {const} */ (["pointerup", "pointercancel"])) desk.addEventListener(type, (e) => {
		if (held && type === "pointerup") {
			held.by(e.clientX - held.x, e.clientY - held.y);
			place();
		}
		held?.done();
		held = undefined;
	});

	/**
	 * @param {Options} options
	 * @returns {[Window | undefined, string | undefined]}
	 */
	function open(options) {
		const { id, above, takes_files } = next ?? { id: "", above: () => [], takes_files: false }, { view, kept, passing } = options;
		next = undefined;
		const prefix = `w${++count}:`, gone = new AbortController(), { signal } = gone;
		const root = document.createElement("article");
		root.tabIndex = -1;
		let { title } = options;
		root.setAttribute("aria-label", title);
		/** What the menu has now, and whether it was asked for by the button, which it then stands at. */
		let items = /** @type {Item[]} */ ([]), is_by_button = false;
		/** The pointer that is on the bar, and where it went down. @type {{ e: PointerEvent, moves: boolean } | undefined} */
		let on_bar;

		/** @param {string} name @param {boolean} is_in_text @param {{ x?: number, y?: number, on?: string }} [event] */
		const press = (name, is_in_text, { x, y, on } = {}) => options.press(name, is_in_text, { x, y, is_held: false, on });
		/** @param {{ clientX: number, clientY: number }} e */
		function inside({ clientX, clientY }) {
			const { left, top } = root.getBoundingClientRect();
			return { x: clientX - left, y: clientY - top };
		}

		/** @returns {Page} */
		function page() {
			const own = options.page(), sheet = with_bar(own.look, options.seen()), rule = (/** @type {string} */ name) => sheet.get(name);
			/** @type {Thing[]} */
			const path = [], bar = [];
			for (const { name, to } of above()) path.push({ kind: "link", key: to, look: rule("bar_above"), text: name, to }, { kind: "text", key: `${to} /`, look: rule("bar_between"), text: "/" });
			const controls = options.controls();
			// Elsewhere, what is said or asked takes the place of the name.
			if (!controls.some((one) => one.id === "name")) path.push({ kind: "heading", key: "name", look: rule("bar_name"), text: title });
			for (const one of controls) {
				const { field, done } = one;
				if (one.id === "name") {
					path.push({ kind: "heading", key: "name", look: rule("bar_name"), text: one.label });
					if (one.lines.length > 0) bar.push({ kind: "text", key: "lines", look: rule("bar_line"), text: one.lines.join("\n") });
				} else if (one.id === "said") bar.push({ kind: "text", key: "said", look: rule("bar_line"), text: one.label, live: "status" });
				else if (one.id === "typed" && field) bar.push({ kind: "field", key: "typed", look: rule("bar_field"), label: one.label, field, done: (how) => done?.(how === "enter" ? field.text() : undefined) });
				else if (one.id === "apply") bar.push({ kind: "button", key: "apply", look: rule("bar_press"), text: one.label, press: () => void press("apply:click", false, { on: "apply" }) });
			}
			bar.push({
				kind: "button", key: "menu", look: rule("bar_press"), text: "Menu", menu: () => items,
				press() {
					is_by_button = true;
					press("handle:click", false, { on: "handle" });
					is_by_button = false;
				},
			}, { kind: "button", key: "close", look: rule("bar_press"), text: "×", label: "Close", press: () => close(false) });
			let { main } = own;
			// What can't be changed is a text, and no field.
			if (main.kind === "field" && !main.field.can_change()) main = { kind: "text", key: main.key, look: main.look, letters: main.letters, text: main.field.text(), coloring: main.field.coloring };
			return { ...own, look: sheet, main, top: [{ kind: "group", key: "bar", look: rule("bar"), children: [{ kind: "group", is_navigation: true, key: "path", label: "Path", look: rule("bar_path"), children: path }, ...bar] }, ...own.top] };
		}

		const put_on = sheets((name) => view.pictures?.(name), root);
		/** @type {ReturnType<typeof setTimeout> | undefined} */
		let timer;
		/** @param {number} x @param {number} y */
		const ask_menu = (x, y) => void press("right:down", false, inside({ clientX: x, clientY: y }));

		/** @param {boolean} is_lost */
		function close(is_lost) {
			if (signal.aborted) return;
			shown.keep();
			gone.abort();
			clearTimeout(timer);
			const was_active = stack.active() === id;
			stack.remove(id);
			all.delete(id);
			root.remove();
			options.closed(is_lost);
			place();
			if (!was_active) return;
			const now = stack.active();
			if (now !== undefined) all.get(now)?.root.focus({ preventScroll: true });
			shared.activated(now);
		}

		for (const one of all.values()) one.keep();
		const { w, h } = options.first ?? { w: FIRST_W, h: FIRST_H };
		stack.add(id, w, h);
		const { place: known } = Object.fromEntries(options.remembered);
		if (typeof known === "object" && known.is === "object") {
			const { x, y, is_filling } = Object.fromEntries(known.fields);
			if (typeof x === "number" && typeof y === "number") stack.move(id, x, y);
			stack.fill(id, is_filling === true);
		}
		/** The person has put it elsewhere. */
		function moved() {
			const [one] = stack.find(id);
			if (one) options.remember("place", { is: "object", fields: new Map(Object.entries({ x: one.x, y: one.y, is_filling: one.is_filling })) });
		}
		desk.append(root);
		const entry = { root, keep: () => {}, moved, was: { y: 0, is_shown: false } };
		all.set(id, entry);
		place();
		const shown = show({
			root, prefix, signal, kept, page,
			wear(page) {
				const seen = options.seen();
				put_fonts(root.style, seen);
				root.style.setProperty("--edge", looks.hex(seen.line));
				root.style.setProperty("--backdrop", seen.window < 1 && seen.blurs.window ? BLUR : "none");
				root.style.setProperty("--round", `${seen.round.window}px`);
				return put_on(page);
			},
			pictures: (name) => view.large?.(name)?.picture ?? view.pictures?.(name),
			stepped: (name) => view.large?.(name)?.stepped,
			noted: () => timer ??= setTimeout(() => {
				timer = undefined;
				shown.keep();
				options.used();
			}, 300),
			menu: ask_menu,
		});
		entry.keep = shown.keep;
		root.focus({ preventScroll: true });
		options.came_forward();
		queueMicrotask(() => { if (!signal.aborted && stack.active() === id) shared.activated(id); });

		root.addEventListener("pointerdown", (e) => {
			activate(id);
			const { target } = e;
			if (e.button !== 0 || stack.is_single() || !(target instanceof Element) || target.closest("a, button, input, menu") || !target.closest("article > header")) return;
			on_bar = { e, moves: false };
		}, { signal });
		// Once the finger is lifted, as it can also scroll to what is wanted.
		root.addEventListener("click", (e) => {
			const { x, y } = inside(e);
			if (!(e.target instanceof Element) || e.target.closest("article > header, menu") || !options.picks(window.at(x, y))) return;
			e.preventDefault();
			e.stopImmediatePropagation();
		}, { capture: true, signal });
		// A fast pointer has left the window by the first time that it says so.
		document.addEventListener("pointermove", (e) => {
			if (on_bar?.e.pointerId !== e.pointerId || on_bar.moves) return;
			if (Math.hypot(e.clientX - on_bar.e.clientX, e.clientY - on_bar.e.clientY) < SLOP) return;
			on_bar.moves = press("handle:drag", false, { ...inside(on_bar.e), on: "handle" });
			if (!on_bar.moves || !held) return;
			held.by(e.clientX - held.x, e.clientY - held.y);
			place();
		}, { signal });
		for (const type of /** @type {const} */ (["pointerup", "pointercancel"])) document.addEventListener(type, () => on_bar = undefined, { capture: true, signal });
		root.addEventListener("dblclick", ({ target }) => {
			if (!(target instanceof Element) || target.closest("a, button, input, menu") || !target.closest("article > header")) return;
			stack.fill(id, !stack.placed(id)?.is_filling);
			place();
			moved();
		}, { signal });
		// After what has the focus had its turn, as show.js listens first.
		root.addEventListener("keydown", (e) => {
			if (e.defaultPrevented || e.isComposing) return;
			const key = key_of(e), name = bindings.of_key(key), by_text = bindings.of_text(key);
			const is_in_text = e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement;
			// What is selected is the browser's to copy, and it says itself what is pasted.
			if (name === "ctrl+v" || name === "ctrl+c" && !getSelection()?.isCollapsed) return;
			if ((name !== undefined && press(name, is_in_text)) || (by_text !== undefined && press(by_text, is_in_text))) e.preventDefault();
		}, { capture: true, signal });

		/** @param {Given} given */
		function take(given) {
			passing.take(given);
			passing.over(false);
		}
		root.addEventListener("paste", (e) => {
			if (!e.clipboardData) return;
			const is_in_text = e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement;
			pasted = given_of(e.clipboardData);
			if (press("ctrl+v", is_in_text)) e.preventDefault();
			pasted = undefined;
		}, { signal });
		/** @param {DragEvent} e */
		function under({ clientX, clientY }) {
			const { x, y } = inside({ clientX, clientY });
			passing.under?.(window.at(x, y));
		}
		root.addEventListener("dragstart", (e) => {
			const { target, dataTransfer } = e;
			// Not a text that is selected.
			if (!dataTransfer || !(target instanceof Element) || !getSelection()?.isCollapsed) return;
			const { x, y } = inside(e), [offered] = passing.lifted(window.at(x, y));
			if (!offered) return;
			dataTransfer.effectAllowed = "all";
			// Beside the address, which the browser gives other programs.
			for (const type of offered.types) if (type.includes("/x-")) offered.write(type, (text) => { if (text !== undefined) dataTransfer.setData(type, text); });
		}, { signal });
		root.addEventListener("dragover", (e) => {
			if (!e.dataTransfer) return;
			const type = passing.takes(given_of(e.dataTransfer), true);
			if (type === undefined) return;
			e.preventDefault();
			e.dataTransfer.dropEffect = type === FILES ? "copy" : "move";
			passing.over(true);
			under(e);
		}, { signal });
		root.addEventListener("dragleave", ({ relatedTarget }) => { if (!(relatedTarget instanceof Node && root.contains(relatedTarget))) passing.over(false); }, { signal });
		root.addEventListener("drop", (e) => {
			if (!e.dataTransfer) return;
			const given = given_of(e.dataTransfer);
			if (passing.takes(given, true) === undefined) return;
			e.preventDefault();
			activate(id);
			under(e);
			take(given);
		}, { signal });

		/** @type {Window} */
		const window = {
			close: () => close(false), forget() {},
			go_to: () => activate(id), come_forward: () => activate(id),
			set_title(now) {
				title = now;
				root.setAttribute("aria-label", title);
			},
			size() {
				const [one] = stack.find(id);
				return [one?.w ?? 0, one?.h ?? 0];
			},
			// The person says how large windows are here, and not what is in them.
			reshape: (_, cannot) => cannot(),
			copy(offered) {
				const type = selections.text_type(new Map(offered.types.map((one) => [one, true]))), texts = new Map();
				for (const one of offered.types) if (one === type || one.includes("/x-")) offered.write(one, (text) => { if (text !== undefined) texts.set(one === type ? "text/plain" : one, text); });
				if (texts.size > 0 && !copy(texts)) shared.log("The browser didn't allow copying.");
				set_copied(offered);
			},
			clipboard: () => pasted ?? (copied && selections.from_here(copied, queueMicrotask)), copied: (hear) => hear(undefined),
			at(x, y) {
				const { left, top } = root.getBoundingClientRect(), out = [];
				for (let node = document.elementFromPoint(left + x, top + y); node && root.contains(node); node = node.parentElement) if (node.id.startsWith(prefix)) out.push(path_of(node.id.slice(prefix.length)));
				return out;
			},
			box(is_it) {
				for (const node of root.querySelectorAll("[id]")) {
					if (!node.id.startsWith(prefix) || !is_it(path_of(node.id.slice(prefix.length)))) continue;
					const { left, top, width, height } = node.getBoundingClientRect(), { x, y } = inside({ clientX: left, clientY: top });
					return { x, y, w: width, h: height };
				}
				return undefined;
			},
			open_menu(x, y, _, in_slots, others, chosen) {
				/** @type {(slot: number) => (one: MarkingItem) => Item} */
				const item = (slot) => ({ id: key, label }) => ({ key, text: label, press: () => chosen("run", key, slot) });
				items = [...[...in_slots].sort(([a], [b]) => a - b).map(([slot, one]) => item(slot)(one)), ...others.map(item(0))];
				if (is_by_button) return;
				const { left, top } = root.getBoundingClientRect();
				shown.open_menu(`${prefix}bar/menu`, left + x, top + y);
			},
			hide_controls: () => false,
			move() {
				const at = stack.placed(id), from = on_bar?.e;
				if (!at || !from || at.is_filling) return false;
				desk.setPointerCapture(from.pointerId);
				held = { pointer: from.pointerId, x: from.clientX, y: from.clientY, by: (dx, dy) => stack.move(id, at.x + dx, at.y + dy), done: moved };
				return true;
			},
			// The browser says itself when something is dragged.
			drag: () => false,
			open_chooser() {},
			tools: takes_files ? [{ id: "upload", run() {
				const input = document.createElement("input");
				input.type = "file";
				input.multiple = true;
				input.addEventListener("change", () => {
					passing.under?.([]);
					take(given_files(Array.from(input.files ?? [])));
				});
				input.click();
			} }] : [],
		};
		return [window, undefined];
	}

	/** @type {Presentation} */
	const own = { REMEMBERED: ["place"], open, open_palette: (options) => open_palette(options, shared.bindings) };
	return {
		own, activate, active: () => stack.active(), is_single: () => stack.is_single(),
		/** Has the next window called that. @param {Named} named */
		name(named) {
			next = named;
		},
	};
}

/**
 * The command palette is a modal dialog, so the browser closes it on Escape or the back gesture.
 * @param {PaletteOptions} options
 * @param {Bound} bound
 * @returns {[PaletteWindow | undefined, string | undefined]}
 */
function open_palette({ title, kept, page, pictures, commands, seen, closed }, bound) {
	const dialog = document.createElement("dialog"), root = document.createElement("article");
	const gone = new AbortController(), { signal } = gone;
	dialog.className = "palette";
	dialog.setAttribute("aria-label", title);
	dialog.append(root);
	document.body.append(dialog);
	const put_on = sheets(pictures, root);
	dialog.showModal();
	show({
		root, prefix: "palette:", signal, kept, page, pictures,
		wear(page) {
			put_fonts(dialog.style, seen());
			dialog.style.setProperty("--edge", looks.hex(seen().line));
			dialog.style.setProperty("--backdrop", seen().blurs.finder ? BLUR : "none");
			dialog.style.setProperty("--round", `${seen().round.window}px`);
			return put_on(page);
		},
	});
	dialog.addEventListener("close", () => {
		gone.abort();
		dialog.remove();
		closed(undefined);
	}, { signal });
	// What is around it belongs to the dialog as well.
	dialog.addEventListener("click", (e) => { if (e.target === dialog) dialog.close(); }, { signal });
	dialog.addEventListener("keydown", (e) => {
		if (e.isComposing) return;
		const name = bindings.of_key(key_of(e));
		if (name === undefined || !bindings.run(bound, commands, "palette", name, true, { is_held: false })) return;
		e.preventDefault();
		e.stopPropagation();
	}, { capture: true, signal });
	return [{ close: () => dialog.close(), pass_on() {}, copy: (offered) => copy_offered(offered, console.warn) }, undefined];
}

/**
 * Copies the text of what is offered, if it has any.
 * @param {Parameters<Window["copy"]>[0]} offered
 * @param {(text: string) => void} log
 */
function copy_offered(offered, log) {
	const type = selections.text_type(new Map(offered.types.map((one) => [one, true])));
	if (type !== undefined) offered.write(type, (text) => { if (text !== undefined && !copy(new Map([["text/plain", text]]))) log("The browser didn't allow copying."); });
}

/**
 * Also over plain HTTP, where scripts can't use navigator.clipboard.
 * @param {Map<string, string>} texts by type
 */
function copy(texts) {
	let is_done = false;
	/** @param {ClipboardEvent} e */
	function give(e) {
		for (const [type, text] of texts) e.clipboardData?.setData(type, text);
		e.preventDefault();
		e.stopImmediatePropagation();
		is_done = true;
	}
	addEventListener("copy", give, { capture: true });
	document.execCommand("copy");
	removeEventListener("copy", give, { capture: true });
	return is_done;
}
