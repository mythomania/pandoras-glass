// How the windows of things are shown in a page (lua/everything/presentation.lua): each is an `article`, and lua/window/stack.lua says where. Where two don't fit beside each other, the
// active one fills the page, which the browser then scrolls as any other.
//
// What is said about a thing, its menu and its other controls are in a bar at the top of its window, as there is no room beside it, and a finger points at nothing without pressing it.
import { Changes } from "../things/changes.js";
import * as code_colors from "../ui/code_colors.js";
import * as bindings from "../ui/bindings.js";
import * as backdrops from "./backdrop.js";
import * as looks from "../ui/looks.js";
import { put_fonts } from "./fonts.js";
import { DOWNLOAD } from "./handed.js";
import * as selections from "../window/selections.js";
import * as stacks from "../window/stack.js";
import { FILES, given_files, given_of } from "../window/transfer.js";
import { key_of, show } from "../show.js";
import { sheets } from "../sheets.js";
/** @import { Item as MarkingItem } from "../ui/marking.js" */
/** @import { Dialog, Item, Page, Thing } from "../ui/things.js" */
/** @import { Difference } from "../differences.js" */
/** @import { Sheet } from "../ui/looks.js" */
/** @import { Given, Offered } from "../window/selections.js" */
/** @import { Seen } from "./seen.js" */
/** @import { Bound } from "../ui/bindings.js" */
/** @import { Options, PaletteOptions, PaletteWindow, Presentation, Window } from "./presentation.js" */

/** Logical pixels: how far outside a window it's still resized; how far a pointer moves before it is a drag (as in planes.js); the size of new windows. */
const EDGE = 10, SLOP = 4, FIRST_W = 640, FIRST_H = 480;

/** The key of the row of buttons. */
const BUTTONS = "buttons";

const OWN = new CSSStyleSheet();
OWN.replaceSync(`
body { min-height: 100dvh; }
article[hidden] { display: none !important; }
article:focus { outline: none; }
/* The text of the window itself: there, the caret says enough. */
article > main > textarea:focus, article > section > textarea:focus { outline: none; }
/* Beside ☰ and Close, with a line for each if it's long. */
.bar > nav, .bar > :is([id$="bar/said"], [id$="bar/lines"]) { flex: 1 1 0; min-width: 8rem; }
.bar > .bar_buttons { flex: 1 0 100%; }
.bar > [id$="bar/menu"] { display: contents; }
.bar_above { text-decoration: underline color-mix(in srgb, currentcolor 40%, transparent); text-underline-offset: .2em; }
@media (pointer: coarse) {
	.bar_above, .bar_press, .bar_button { min-height: 44px; min-width: 44px; align-content: center; }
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
		background-image: var(--backdrop-noise, none);
		background-size: var(--noise-size);
		border: 1px solid var(--edge);
		border-radius: var(--round);
		box-shadow: 0 2px 8px rgb(0 0 0 / .25);

		&.active { box-shadow: 0 8px 32px rgb(0 0 0 / .45); }
		&.filling { border: 0; border-radius: 0; }
		&.clear { box-shadow: none; }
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
	background: var(--backdrop-noise, none) 0 0 / var(--noise-size, auto);
	color: inherit;
	backdrop-filter: var(--backdrop, none);

	> article { max-height: min(440px, 100dvh - 16px); overflow: auto; }
	&::backdrop { background: none; }
}
.desk :is(menu[popover], .bar_button) {
	backdrop-filter: var(--marking, none);
	background-image: var(--marking-noise, none);
	background-size: var(--noise-size);
}
.desk :is(.help_popup, dialog[id*="dialog:chooser"]) {
	backdrop-filter: var(--panel, none);
	background-image: var(--panel-noise, none) !important;
	background-size: var(--noise-size) !important;
}
/* Below the button that opened it, as far as there is room. */
.desk dialog[id*="dialog:chooser"]:modal {
	inset: 0 auto auto 0;
	max-width: min(40rem, 100vw - 16px);
	max-height: calc(100dvh - var(--panel-y) - 8px);
	translate: clamp(8px, var(--panel-x), calc(100vw - 100% - 8px)) var(--panel-y);

	div { align-content: start; }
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

/** As ui.markup writes a key into an id. @param {string} key */
const key_id = (key) => key.replaceAll(" ", "+");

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
	const { fill, line, active, halo } = seen.marking, own_halo = halo && { color: looks.color("bar_halo", halo.color), wide: halo.wide };
	const { panel } = seen, panel_halo = panel.halo && { color: looks.color("bar_panel_halo", panel.halo.color), wide: panel.halo.wide };
	const { added, removed } = code_colors.changed(seen.colors.ink);
	const press = { across: 0.625, down: 0.375, round: 0.375, when: [{ hovered: true, fill: looks.color("bar_pointed", 0x20808080) }] };
	const out = looks.sheet(new Map([...sheet,
		["bar", { lay: { kind: "across", gap: 0.25 }, across: 0.5, down: 0.25 }],
		["bar_buttons", { lay: { kind: "across", gap: 0.25 } }],
		["bar_path", { lay: { kind: "across", gap: 0.25 } }],
		["bar_above", { down: 0.25, when: [{ hovered: true, solid: 0.7 }] }],
		["bar_between", { down: 0.25, solid: 0.5 }],
		["bar_name", { weight: 600, down: 0.25 }],
		["bar_line", { size: 0.875, solid: 0.75, down: 0.25 }],
		["bar_press", press],
		// As opaque as what is beside a window on the desktop, whatever is behind the window.
		["bar_button", { ...press, line: looks.color("bar_line", line), fill: looks.color("bar_menu", fill), halo: own_halo, when: [{ hovered: true, fill: looks.color("bar_active", active) }] }],
		["changes", { lay: { kind: "down", gap: 0.75 }, across: 0.75, down: 0.5 }],
		["change", { lay: { kind: "down" } }],
		["added", { fill: looks.color("added", added), across: 0.25 }],
		["removed", { fill: looks.color("removed", removed), across: 0.25 }],
		["bar_pale", { size: 0.875, solid: 0.75 }],
		["bar_panel", { lay: { kind: "down", gap: 0.625 }, across: 0.875, down: 0.75, round: 0.5, line: looks.color("bar_panel_line", panel.line), fill: looks.color("bar_panel_fill", panel.fill), halo: panel_halo }],
		["bar_groups", { lay: { kind: "tiles", gap: 1.25, least: 9 } }],
		["bar_group", { lay: { kind: "down", gap: 0.25 } }],
		["bar_one", { spread: true, lay: { kind: "down", gap: 0.25 } }],
		["bar_field", { across: 0.375, down: 0.25, round: 0.375, line: looks.color("bar_line", seen.colors.line) }],
		// As the marking menu of a window on the desktop.
		["menu", { fill: looks.color("bar_menu", fill), line: looks.color("bar_line", line), round: 0.375, down: 0.25, halo: own_halo }],
		["item", { across: 0.75, down: 0.375, when: [{ active: true, fill: looks.color("bar_active", active) }] }],
	]));
	sheets_with_bar.set(sheet, out);
	return out;
}

/**
 * One exactly of these choices, as a list's source.
 * @param {{ id: string, label: string }[]} choices
 */
const source_of = (choices) => ({
	count: () => choices.length, key_at: (/** @type {number} */ i) => choices[i - 1]?.id, name: (/** @type {string} */ id) => choices.find((one) => one.id === id)?.label ?? id,
	index_of: (/** @type {string} */ id) => /** @type {[number | undefined, boolean]} */ ([choices.findIndex((one) => one.id === id) + 1 || undefined, choices.some((one) => one.id === id)]),
});

/**
 * The panel of a ui.chooser: what can be set is in fields of the browser.
 * @param {NonNullable<import("./presentation.js").Control["chooser"]>} own
 * @param {boolean} open
 * @param {() => void} close
 * @param {(name: string) => import("../ui/looks.js").Rule | undefined} rule
 * @returns {Dialog}
 */
function panel_of(own, open, close, rule) {
	const key = `chooser ${own.id}`, { field } = own;
	/** @type {Thing[]} */
	const children = [], groups = [];
	if (open) {
		if (field) children.push({ kind: "field", key: "field", look: rule("bar_field"), label: own.label, field, done: (how) => { if (how === "enter") close(); } });
		own.groups().forEach(({ label, is, choices }, i) => {
			const at = `${i}`;
			/** @type {Thing[]} */
			const inside = label ? [{ kind: "text", key: "label", look: rule("bar_pale"), text: label }] : [];
			if (is === "one") inside.push({ kind: "one_of", key: "choices", look: rule("bar_one"), label: label || own.label, source: source_of(choices), value: choices.find((one) => one.is_on)?.id, set: (id) => own.pick(id) });
			else for (const { id, label, note, is_on } of choices) {
				if (is === "any") inside.push({ kind: "check", key: id, text: note ? `${label} (${note})` : label, checked: String(is_on), set: () => own.pick(id) });
				else inside.push({ kind: "button", key: id, look: rule("bar_press"), text: note ? `${label} (${note})` : label, label, press() { own.pick(id); close(); } });
			}
			if (choices.length > 0) (label ? groups : children).push({ kind: "group", key: at, look: rule("bar_group"), label: label || own.label, children: inside });
		});
		if (groups.length > 0) children.splice(field ? 1 : 0, 0, { kind: "group", key: "groups", look: rule("bar_groups"), children: groups });
		const { clear } = own;
		if (clear && own.is_kept()) children.push({ kind: "button", key: "clear", look: rule("bar_press"), text: `Remove ${own.label.toLowerCase()}`, press() { clear(); close(); } });
		children.push({ kind: "button", key: "close", look: rule("bar_press"), text: "Close", press: close });
	}
	return { kind: "dialog", key, look: rule("bar_panel"), name: own.label, open, close, children };
}

/** Pictures that are only made of colors and lines, by their names. @type {Map<string, import("../ui/markup.js").Picture>} */
const drawn = new Map();
/** @param {string} name @param {number} side @param {string} inside */
function draw(name, side, inside) {
	if (!drawn.has(name)) drawn.set(name, { address: URL.createObjectURL(new Blob([`<svg xmlns="http://www.w3.org/2000/svg" width="${side}" height="${side}">${inside}</svg>`], { type: "image/svg+xml" })), w: side, h: side });
	return name;
}
/** @param {string} id @param {number[][]} lines as in lua/ui/buttons.lua @param {number} color */
const sign_picture = (id, lines, color) => draw(`sign ${id} ${color}`, 16,
	`<g transform="translate(1 1)" fill="none" stroke="${looks.hex(color)}" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">${lines.map((line) => `<polyline points="${line.join(" ")}"/>`).join("")}</g>`);
/** The name of a picture of this color; one that is transparent is crossed out. @param {number} color */
function swatch(color) {
	const hex = looks.hex(color), inside = color < 2 ** 24 ? '<path d="M3 13L13 3" stroke="#888" stroke-width="1.5"/>' : `<circle cx="8" cy="8" r="7" fill="${hex}"/>`;
	return draw(`swatch ${hex}`, 16, `${inside}<circle cx="8" cy="8" r="7" fill="none" stroke="#888"/>`);
}

/** So many lines of changes are shown at once. */
const MOST_CHANGED = 1000;

/**
 * What was changed in a text, beside it. A minus or plus before each line says it without colors, too.
 * @param {Difference} difference
 * @param {(line: number) => void} go to a line of the text, counted from 1
 * @param {(name: string) => import("../ui/looks.js").Rule | undefined} rule
 * @returns {import("../ui/things.js").Group}
 */
function changes_of({ before, after, regions }, go, rule) {
	/** @type {Thing[]} */
	const children = [{ kind: "text", key: "count", look: rule("bar_pale"), text: regions.length === 1 ? "1 change" : `${regions.length} changes`, live: "status" }];
	let left = MOST_CHANGED;
	for (const { from_before, to_before, from_after, to_after } of regions) {
		if (left <= 0) {
			children.push({ kind: "text", key: "more", look: rule("bar_pale"), text: "The other changes aren't shown." });
			break;
		}
		const line = from_after + 1, name = to_after - from_after > 1 ? `Lines ${line} to ${to_after}` : `Line ${line}`;
		/** @type {Thing[]} */
		const inside = [{ kind: "button", key: "go", look: rule("bar_press"), text: name, press: () => go(line) }];
		for (const [key, sign, lines] of /** @type {const} */ ([["removed", "−", before.slice(from_before, to_before)], ["added", "+", after.slice(from_after, to_after)]])) {
			if (lines.length === 0) continue;
			const some = lines.slice(0, Math.max(1, left));
			left -= some.length;
			inside.push({ kind: "text", key, look: rule(key), letters: "fixed", text: some.map((one) => `${sign} ${one}`).join("\n") + (some.length < lines.length ? "\n…" : "") });
		}
		children.push({ kind: "group", key: `${from_before} ${from_after}`, look: rule("change"), label: name, children: inside });
	}
	return { kind: "group", key: "changes", look: rule("changes"), label: "Changes", children };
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
		/** What the menu has now. */
		let items = /** @type {Item[]} */ ([]);
		/** The ui.chooser whose panel is open. @type {string | undefined} */
		let chooser;
		const chooser_noted = new Changes();
		/** @param {string | undefined} id */
		function open_chooser(id) {
			chooser = id;
			const button = id === undefined ? null : root.querySelector(`[id$="/${key_id(`chooser ${id}`)}"]`);
			if (button) {
				const { left, bottom } = button.getBoundingClientRect();
				root.style.setProperty("--panel-x", `${Math.round(left)}px`);
				root.style.setProperty("--panel-y", `${Math.round(Math.max(8, Math.min(bottom + 4, innerHeight / 2)))}px`);
			}
			chooser_noted.wrote("open");
		}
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
			const path = [], bar = [], tools = [], first = [], choosers = [], actions = [], last = [];
			/** @type {Dialog[]} */
			const panels = [];
			chooser_noted.read("open");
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
				else if (one.chooser) {
					const own = one.chooser, { id, label } = own, says = own.says(), is_all = id === "more";
					const color = own.color?.();
					/** @type {Thing} */
					const button = { kind: "button", key: `chooser ${id}`, look: rule("bar_button"), text: is_all ? "☰" : color === undefined ? says ?? label : "", picture: color === undefined ? undefined : swatch(color), label: says ? `${label}: ${says}` : label, press: () => open_chooser(id) };
					(is_all ? last : choosers).push(button);
					panels.push(panel_of(own, chooser === id, () => open_chooser(undefined), rule));
				} else if (one.buttons) for (const { id, label, is_on, sign } of one.buttons()) {
					if (id === "close") continue;
					// Only the sign, as its name would leave no room for the settings of the tool.
					const picture = sign && sign_picture(id, sign, options.seen().colors.ink);
					(one.id === "actions" ? actions : one.id === "tools" ? tools : first).push({ kind: "button", key: `${one.id} ${id}`, look: rule("bar_button"), picture, text: (is_on ? "✓ " : "") + (picture ? "" : label), label: is_on ? `${label} (on)` : label, press: () => one.run?.(id) });
				}
			}
			bar.push(...last, { kind: "button", key: "close", look: rule("bar_button"), text: "×", label: "Close", press: () => close(false) },
				// The menu that a right click opens, wherever that was.
				{ kind: "group", key: "menu", label: "Menu", menu: () => items, children: [] });
			// The settings of a tool have to stay within reach, so these have a line of their own, or two.
			if (tools.length > 0) bar.push({ kind: "group", key: "tools", look: rule("bar_buttons"), label: "Tools", children: [...tools, ...choosers] });
			// Those that don't fit are left out from the end (fit).
			const buttons = [...first, ...tools.length > 0 ? [] : choosers, ...actions];
			if (buttons.length > 0) bar.push({ kind: "group", key: BUTTONS, look: rule("bar_buttons"), label: "Actions", children: buttons });
			let { main, side } = own;
			const difference = main.kind === "field" && main.field.has_lines() ? main.field.difference() : undefined;
			if (difference) side = changes_of(difference, (line) => {
				const node = root.querySelector("main > textarea, section > textarea");
				if (!(node instanceof HTMLTextAreaElement)) return;
				const lines = node.value.split("\n"), from = lines.slice(0, line - 1).reduce((sum, one) => sum + one.length + 1, 0);
				node.focus();
				node.setSelectionRange(from, from + (lines[line - 1]?.length ?? 0));
				// Browsers don't agree on whether selecting scrolls. Without long lines this is the place.
				node.scrollTop = (line - 0.5) / lines.length * node.scrollHeight - node.clientHeight / 2;
			}, rule);
			// What can't be changed is a text, and no field.
			if (main.kind === "field" && !main.field.can_change()) main = { kind: "text", key: main.key, look: main.look, letters: main.letters, text: main.field.text(), coloring: main.field.coloring };
			return { ...own, look: sheet, main, side, dialogs: [...own.dialogs ?? [], ...panels], top: [{ kind: "group", key: "bar", look: rule("bar"), children: [{ kind: "group", is_navigation: true, key: "path", label: "Path", look: rule("bar_path"), children: path }, ...bar] }, ...own.top] };
		}

		/** The room and the buttons that were fitted last, and which of them were left out. */
		let fitted = "";
		/** Leaves out the buttons that would need a second line, as the menu with all actions has them, too. */
		function fit() {
			const row = document.getElementById(`${prefix}bar/${BUTTONS}`), all = /** @type {HTMLElement[]} */ (Array.from(row?.children ?? []));
			const state = () => `${row?.clientWidth} ${all.map((one) => `${one.style.display}${one.textContent}`).join("\n")}`;
			if (!row || state() === fitted) return;
			for (const one of all) one.style.display = "";
			// Those with a sign aren't as high as those with a text.
			const [one] = all, below = one ? one.offsetTop + one.offsetHeight : 0;
			for (const one of all.filter(({ offsetTop }) => offsetTop >= below)) one.style.display = "none";
			fitted = state();
		}
		const watching = new ResizeObserver(fit);
		watching.observe(root);
		signal.addEventListener("abort", () => watching.disconnect());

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
		// Outside of the panel of a chooser is its backdrop, which belongs to it.
		root.addEventListener("click", ({ target, clientX: x, clientY: y }) => {
			if (chooser === undefined || !(target instanceof HTMLDialogElement)) return;
			const { left, top, right, bottom } = target.getBoundingClientRect();
			if (x < left || x > right || y < top || y > bottom) open_chooser(undefined);
		}, { signal });
		const shown = show({
			root, prefix, signal, kept, page,
			wear(page) {
				const seen = options.seen();
				const { is_paper = false } = view;
				put_fonts(root.style, seen);
				root.style.setProperty("--edge", is_paper ? looks.hex(seen.line) : "transparent");
				backdrops.put(root.style, "backdrop", is_paper ? seen.backdrop.window : [], seen.window);
				backdrops.put(root.style, "marking", seen.backdrop.marking, seen.marking_opacity);
				backdrops.put(root.style, "panel", seen.backdrop.panel, seen.panel_opacity);
				root.style.setProperty("--round", `${seen.round.window}px`);
				root.classList.toggle("clear", !is_paper || seen.window === 0);
				return put_on(page);
			},
			pictures: (name) => drawn.get(name) ?? view.pictures?.(name) ?? view.large?.(name)?.picture,
			stepped: (name) => view.large?.(name)?.stepped,
			drawn: (name) => view.documents?.(name),
			noted() {
				fit();
				timer ??= setTimeout(() => {
					timer = undefined;
					shown.keep();
					options.used();
				}, 300);
			},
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
			// It closes the dialog, which the browser does.
			if (key.key === "escape" && root.querySelector("dialog:modal")) return;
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
			passing.under?.(window.at(x, y), x, y);
		}
		root.addEventListener("dragstart", (e) => {
			const { target, dataTransfer } = e;
			// Not a text that is selected.
			if (!dataTransfer || !(target instanceof Element) || !getSelection()?.isCollapsed) return;
			const { x, y } = inside(e), [offered] = passing.lifted(window.at(x, y));
			if (!offered) return;
			dataTransfer.effectAllowed = "all";
			// Beside the address, which the browser gives other programs.
			for (const type of offered.types) if (type.includes("/x-") || type === DOWNLOAD) offered.write(type, (text) => { if (text !== undefined) dataTransfer.setData(type, text); });
		}, { signal });
		root.addEventListener("dragover", (e) => {
			if (!e.dataTransfer) return;
			const given = given_of(e.dataTransfer, e);
			// Over what isn't a folder; otherwise takes() says it.
			e.dataTransfer.dropEffect = e.dataTransfer.types.includes(FILES) ? "copy" : "move";
			if (passing.takes(given, true) === undefined) return;
			e.preventDefault();
			passing.over(true);
			under(e);
		}, { signal });
		root.addEventListener("dragleave", ({ relatedTarget }) => { if (!(relatedTarget instanceof Node && root.contains(relatedTarget))) passing.over(false); }, { signal });
		root.addEventListener("drop", (e) => {
			if (!e.dataTransfer) return;
			const given = given_of(e.dataTransfer, e);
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
			open_chooser,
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
			tools: takes_files ? [{ id: "upload", run() {
				const input = document.createElement("input");
				input.type = "file";
				input.multiple = true;
				input.addEventListener("change", () => {
					passing.under?.([], 0, 0);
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
			backdrops.put(dialog.style, "backdrop", seen().backdrop.finder, 0);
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
