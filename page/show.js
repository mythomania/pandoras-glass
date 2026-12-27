// Shows a description (ui/things.js) as the page, as lua/ui/shown.lua does in a window: keeps the elements up to date and
// passes on what is done. Whatever a browser does by itself is left to it.
import * as changes from "./things/changes.js";
import * as markup from "./ui/markup.js";
import * as menus from "./ui/menu.js";
import steps from "./ui/steps.js";
import { ColoredTexts } from "./colored.js";
import { EditedTexts } from "./edited.js";
import { HelpedTexts } from "./helped.js";
import { leave, match, match_all, origin } from "./match.js";
import { Drawn } from "./drawn.js";
import { Planes, has_way, key_on, listen_to_planes, plane_at, press_on } from "./planes.js";
import { Rows } from "./rows.js";
import { look_after_place } from "./seen.js";
import { Port } from "./port.js";
/** @import { Place } from "./rows.js" */
/** @import { Is, Key } from "./ui/control.js" */
/** @import { Kept } from "./ui/kept.js" */
/** @import { Field } from "./ui/field.js" */
/** @import { Pictures } from "./planes.js" */
/** @import { Item, Page, Table, Thing } from "./ui/things.js" */

const KEYS = new Map(Object.entries({
	ArrowUp: "up", ArrowDown: "down", ArrowLeft: "left", ArrowRight: "right", PageUp: "page_up", PageDown: "page_down",
	Home: "home", End: "end", Enter: "enter", Escape: "escape", Tab: "tab", Backspace: "backspace", Delete: "delete",
	Insert: "insert", " ": "space",
}));

/**
 * @param {KeyboardEvent} e
 * @returns {Key}
 */
export function key_of(e) {
	// AltGr is told as Ctrl and Alt together, but only types.
	const types = e.getModifierState("AltGraph");
	return {
		key: KEYS.get(e.key) ?? e.key.toLowerCase(),
		text: [...e.key].length === 1 ? e.key : undefined,
		shift: e.shiftKey, ctrl: e.ctrlKey && !types, alt: e.altKey && !types, super: e.metaKey,
		again: e.repeat, time: e.timeStamp,
	};
}

/**
 * Whether a text that is being typed has a use for the key, as in lua/ui/behaviors.lua.
 * @param {Key} key
 * @param {boolean} has_lines
 * @param {boolean} can_change
 */
function is_typing(key, has_lines, can_change) {
	const { key: name = "", text } = key;
	if (["left", "right", "home", "end"].includes(name)) return true;
	if (!can_change) return ["up", "down", "page_up", "page_down"].includes(name) ? has_lines && !key.ctrl : key.ctrl && !key.alt && !key.super && ["a", "c", "v", "x"].includes(name);
	if (["backspace", "delete"].includes(name)) return true;
	if (["up", "down", "page_up", "page_down", "enter"].includes(name)) return has_lines && !key.ctrl;
	if (key.ctrl) return !key.alt && !key.super && ["a", "c", "v", "x", "y", "z"].includes(name);
	return text !== undefined && !key.alt && !key.super;
}

/**
 * A table on the page. shows, active, asked: as it was described last. first: the first line that was seen before that.
 * @typedef {object} Shown
 * @property {Rows} rows
 * @property {Table} el
 * @property {changes.Reader} reader
 * @property {string | undefined} shows
 * @property {number} asked
 * @property {string | undefined} active
 * @property {number | undefined} first
 */

/**
 * pictures, documents: as for ui/markup.js; a document that has changed has another address, or the browser wouldn't ask for it. drawn: as in drawn.js. stepped, share: as Pictures in planes.js. wear: puts the style sheet of its look in place, as in sheets.js. noted: called when something may have changed that is
 * worth keeping. keep() puts into `kept` where one is by now, which only the browser knows: the places in tables, the focus and
 * what is selected in fields. What was kept before is there again at the start.
 * root: the element that has the page in it; prefix: what all ids in that begin with, if it isn't the only page in the document; signal: aborted when it's gone.
 * @param {{ root?: HTMLElement, prefix?: string, signal?: AbortSignal, kept: Kept, page: () => Page, wear: (page: Page) => boolean, pictures?: markup.Options["pictures"], documents?: markup.Options["documents"], drawn?: import("./drawn.js").Find, stepped?: Pictures["stepped"], share?: Pictures["share"], noted?: () => void, menu?: (x: number, y: number) => void }} options
 * menu(x, y): opens another menu where what is there has none of its own; not on fields, links and selected text, whose menus are the browser's.
 * open_menu(id, x, y): the menu of the thing with that id, there in the browser's window.
 * @returns {{ keep: () => void, open_menu: (id: string, x: number, y: number) => void }}
 */
export function show({ root = document.body, prefix = "", signal, kept, page, wear, pictures, documents, drawn, stepped, share = () => 1, noted = () => {}, menu: other_menu }) {
	const port = new Port(root, signal);
	const asking = kept.asking(), timers = kept.timers();
	const is_rtl = document.dir === "rtl";
	/** @type {markup.Options} */
	const options = { prefix, pictures, documents, is_stepped: (name) => stepped?.(name) !== undefined, is_drawn: (name) => drawn?.(name) !== undefined, is_written: (name) => drawn?.(name)?.is().role === "document", rows: () => [1, 0] };
	const unseen = { ...options, is_unseen: true };
	/** @type {Map<string, Shown>} */
	const tables = new Map();
	/** @type {Map<string, { menu: menus.Menu, owner: Thing }>} */
	const opened = new Map();
	/** @type {Page} */
	let now;
	let is_due = false, is_updating = false, is_by_key = false;
	// What had the focus when it was kept, until it's there or the person goes elsewhere. A line can take a while to come.
	let wanted = kept.focus();

	function soon() {
		if (is_due) return;
		is_due = true;
		queueMicrotask(update);
	}
	const reader = changes.reader(soon);
	const planes = new Planes(root, prefix, signal, kept, soon, { stepped, share, pictures });

	const drawings = drawn && new Drawn(root, drawn, settle, signal);

	/** What had the focus before a field asked for it. @type {Element | null} */
	let before_field = null;

	const edited = new EditedTexts();
	signal?.addEventListener("abort", () => edited.close());
	const colored = new ColoredTexts();
	signal?.addEventListener("abort", () => colored.close());
	const helped = new HelpedTexts(signal);

	function update() {
		is_due = false;
		if (signal?.aborted) return;
		is_updating = true;
		const focused = document.activeElement;
		const list_with_focus = list_around(focused);
		if (!now || reader.changed) describe();
		planes.update();
		drawings?.update();
		for (const table of tables.values()) table.rows.refresh(table.active);
		for (const [id, table] of tables) {
			const { list } = table.el;
			update_active(table, id === list_with_focus || list?.asks === true);
			if (list) list.asks = false;
		}
		for (const [id, { menu }] of opened) show_menu(id, menu);
		for (const node of root.querySelectorAll("input, textarea")) {
			if (node instanceof HTMLInputElement || node instanceof HTMLTextAreaElement) field_of(node)?.select_again(node);
			give_focus(node);
		}
		edited.update([...root.querySelectorAll("textarea")].flatMap((node) => {
			const from = origin(node)?.from, thing = from?.is === "thing" ? from.thing : undefined;
			return thing?.kind === "field" && thing.shows ? [{ node, field: thing.field, shows: thing.shows, numbers: thing.numbers === true }] : [];
		}));
		colored.update([...root.querySelectorAll("textarea, :is(main, section) > :is(p, pre)")].flatMap((node) => {
			const from = origin(node)?.from, thing = from?.is === "thing" ? from.thing : undefined;
			const coloring = thing?.kind === "field" ? thing.field.coloring : thing?.kind === "text" ? thing.coloring : undefined;
			return coloring ? [{ node, coloring }] : [];
		}));
		helped.update([...root.querySelectorAll("textarea")].flatMap((node) => {
			const helping = field_of(node)?.helping;
			return helping ? [{ node, helping }] : [];
		}));
		focus_again();
		// A field that had the focus is gone. The body has it then, where no key reaches this window.
		if (focused && focused !== document.body && !focused.isConnected && document.activeElement === document.body) {
			const heir = before_field?.isConnected && root.contains(before_field) ? before_field : root;
			if (heir instanceof HTMLElement) heir.focus({ preventScroll: true });
		}
		for (const node of root.querySelectorAll("iframe")) fit(node);
		for (const node of root.querySelectorAll("dialog")) {
			const from = origin(node)?.from;
			if (from?.is !== "dialog" || from.dialog.open === node.open) continue;
			if (from.dialog.open) node.showModal();
			else node.close();
		}
		is_updating = false;
		// Drawing can set one, and so can an answer, without anything being pressed.
		if (timers.new.length > 0) {
			clearTimeout(timer);
			timer = setTimeout(settle);
		}
		noted();
	}

	/**
	 * Where one was in that of what a table shows; undefined for its beginning.
	 * @param {string} id
	 * @param {string | undefined} shows
	 * @returns {Place | undefined}
	 */
	function kept_place(id, shows) {
		const { key, index, offset } = kept.place(`${id.slice(prefix.length)} ${shows ?? ""}`);
		return key === undefined || index <= 1 ? undefined : { id: key, index, top: offset, first: index };
	}
	/**
	 * One that was left at its beginning begins there again, whatever is first by then.
	 * @param {string} id
	 * @param {string | undefined} shows
	 * @param {Place | undefined} place
	 */
	function keep_place(id, shows, place) {
		const name = `${id.slice(prefix.length)} ${shows ?? ""}`;
		kept.place(name).set(place && place.index > 1 ? { key: place.id, index: place.index, offset: place.top } : { index: 1, offset: 0 });
		kept.let_go(name);
	}
	function keep() {
		for (const [id, { rows, shows, active }] of tables) keep_place(id, shows, rows.place(active));
		planes.keep();
		const node = document.activeElement;
		// A line stands for its list, which says itself which one is active.
		const path = node?.localName === "tr" ? node.closest("table")?.id : node?.id;
		// While the window hasn't the focus, the page still says who has it there.
		if (!wanted && root.contains(node)) kept.set_focus(path?.startsWith(prefix) ? path.slice(prefix.length) || undefined : undefined, is_by_key);
		for (const one of root.querySelectorAll("input, textarea")) {
			if (one instanceof HTMLInputElement || one instanceof HTMLTextAreaElement) field_of(one)?.note(one);
		}
	}

	/**
	 * The table that has that in it, or whose menu has it and is closing.
	 * @param {Element | null} node
	 */
	function list_around(node) {
		for (const [id, { menu, owner }] of opened) {
			const element = document.getElementById(id);
			if (!menu.open && owner.kind === "table" && element?.contains(node)) return element.previousElementSibling?.id;
		}
		return node?.closest("table")?.id;
	}

	function describe() {
		const [made, why] = changes.reading(reader, () => {
			const described = page();
			return { described, pieces: markup.page(described, options) };
		});
		if (!made) throw new Error(why);
		const was = now;
		now = made.described;
		/** @param {Page} page */
		const shows = ({ main }) => main.kind === "table" ? main.shows : undefined;
		const is_other = !was || was.look !== now.look || was.main.kind !== now.main.kind || was.main.key !== now.main.key || shows(was) !== shows(now)
			// Nothing is there that could stay where it is.
			|| now.main.kind === "table" && now.main.source.count() === 0;
		// Otherwise the browser holds on to something, too.
		port.node.style.overflowAnchor = "none";
		const let_go = port.hold_still(is_other);
		// Before another look moves them. The line that was active: what has changed may have made another one that.
		const places = new Map([...tables].map(([id, { rows, active }]) => [id, rows.place(active)]));
		if (root === document.body && document.title !== now.title) document.title = now.title;
		if (wear(now)) for (const { rows } of tables.values()) rows.forget_heights();
		const old = new Map([...tables].map(([id, table]) => [id, table.shows]));
		const { y } = port;
		match_all(root, made.pieces);
		// Firefox 160 can go to the beginning of a short page when something in its top goes.
		if (port.y !== y) port.to(y);
		for (const node of root.querySelectorAll("table")) {
			const from = origin(node)?.from;
			if (from?.is === "thing" && from.thing.kind === "table") update_table(node, from.thing, from.before, places.get(node.id));
		}
		for (const id of old.keys()) {
			if (!document.getElementById(id)) tables.delete(id);
		}
		let_go();
		port.node.style.overflowAnchor = "";
		look_after_place();
	}

	/**
	 * @param {HTMLElement} node
	 * @param {Table} el
	 * @param {string} before what comes before its key in its id
	 * @param {Place | undefined} place where it stood
	 */
	function update_table(node, el, before, place) {
		let table = tables.get(node.id);
		if (!table) {
			const rows = new Rows(node, port, el, (id, index, is_unseen) => {
				const wanted = markup.row(now, tables.get(node.id)?.el ?? el, id, index, is_unseen ? unseen : options, before);
				if (wanted.kind === "words") throw new Error("a line is an element");
				return wanted;
			}, soon);
			table = { rows, el, reader: changes.reader(soon), shows: el.shows, ...asked_of(el), first: undefined };
			tables.set(node.id, table);
			place ??= kept_place(node.id, el.shows);
		}
		const { shows, rows } = table;
		table.el = el;
		table.shows = el.shows;
		table.first = place?.first;
		rows.update(el);
		if (shows !== el.shows) {
			keep_place(node.id, shows, place);
			// Another list begins where it begins, not at its active line.
			Object.assign(table, asked_of(el));
			const before = kept_place(node.id, el.shows);
			rows.go(before);
			if (!before) port.to(0);
		} else rows.go(place);
	}

	/**
	 * The active line, and how often it was asked to be in view.
	 * @param {Table} el
	 */
	function asked_of(el) {
		const { active, asked = 0 } = el.list?.grid() ?? {};
		return { active, asked };
	}

	/**
	 * The active line of a list has the focus if the list has it, or the table itself while that line isn't there. It is
	 * brought into view when that is asked for.
	 * @param {Shown} table
	 * @param {boolean} had_focus
	 */
	function update_active(table, had_focus) {
		const { list } = table.el;
		if (!list) return;
		const [is, why] = changes.reading(table.reader, () => list.grid());
		if (!is) throw new Error(why);
		const { active, asked = 0 } = is;
		const wants_view = asked !== table.asked || active !== table.active;
		const { first } = table;
		const node = active === undefined ? undefined : wants_view ? table.rows.reveal(active, first) : table.rows.node(active);
		// It is brought into view once it's here.
		if (!wants_view || node || active === undefined) Object.assign(table, { asked, active, first: undefined });
		table.rows.mark(node);
		const { activeElement } = document;
		const is_elsewhere = activeElement instanceof HTMLInputElement || activeElement instanceof HTMLTextAreaElement;
		const heir = node instanceof HTMLElement ? node : table.rows.table;
		if (had_focus && !is_elsewhere && heir !== activeElement) heir.focus({ preventScroll: true });
	}

	function focus_again() {
		if (!wanted) return;
		const { activeElement } = document, { by_key } = wanted, path = prefix + wanted.path;
		// The person was faster.
		if (activeElement && activeElement !== root && activeElement !== document.body && !activeElement.matches("[autofocus]") && !tables.has(activeElement.id)) return void (wanted = undefined);
		const node = document.getElementById(path), table = tables.get(path);
		if (!(node instanceof HTMLElement)) return;
		wanted = undefined;
		is_by_key = by_key;
		const line = table?.active === undefined ? undefined : table.rows.node(table.active);
		(line instanceof HTMLElement ? line : node).focus({ preventScroll: true });
	}

	/** @param {Element} node */
	function give_focus(node) {
		const field = field_of(node);
		if (!field?.asks || !(node instanceof HTMLInputElement || node instanceof HTMLTextAreaElement)) return;
		field.asks = false;
		if (document.activeElement !== node) before_field = document.activeElement;
		node.focus();
		if (field.on.is_selected) node.select();
		field.on.is_selected = false;
	}

	/**
	 * @param {EventTarget | null} node
	 * @returns {Field | undefined}
	 */
	function field_of(node) {
		const from = origin(node)?.from;
		return from?.is === "thing" && from.thing.kind === "field" ? from.thing.field : undefined;
	}

	// Menus --------------------------------------------------------------------------------------------------------------

	/**
	 * @param {Item[]} items
	 * @returns {menus.Item[]}
	 */
	function items_of(items) {
		return items.map(({ key, text, press, off, checked, line, items }) => ({
			key, name: text, run: press, disabled: off, checked, line, items: items && (() => items_of(items())),
		}));
	}

	/**
	 * The menu of a button, a group or a table, with its items as they are now.
	 * @param {string} id
	 * @param {Thing} owner
	 * @param {string} before what comes before the key of the owner in its id
	 */
	function menu_of(id, owner, before) {
		const known = opened.get(id);
		if (known) known.owner = owner;
		else {
			const items = () => {
				const thing = opened.get(id)?.owner;
				return items_of((thing && "menu" in thing && thing.menu?.()) || []);
			};
			const menu = new menus.Menu({ name: "", asking, timers, rtl: is_rtl, items });
			opened.set(id, { menu, owner });
		}
		const [, wanted] = markup.thing(now, owner, options, before);
		const node = document.getElementById(id);
		if (node && wanted?.kind === "element") match(node, wanted);
		return opened.get(id);
	}

	/**
	 * Opens or closes its element, and gives the active item the focus.
	 * @param {string} id
	 * @param {menus.Menu} menu
	 */
	function show_menu(id, menu) {
		const node = document.getElementById(id);
		if (!node) return;
		const is_open = node.matches(":popover-open");
		const owner = node.previousElementSibling;
		if (!menu.open) {
			if (!is_open) return;
			const had_focus = node.contains(document.activeElement);
			node.hidePopover();
			// The browser gives the focus back only from the outermost menu.
			if (had_focus && owner instanceof HTMLElement && node.parentElement?.closest("menu")) owner.focus();
			return;
		}
		if (!is_open) {
			if (hold?.held) {
				// A mouse gives what the menu is about the focus as it goes down, a finger only when it comes up, which then does
				// nothing else. Coming up also closes the menu, so it can be the second time.
				if (hold.held instanceof HTMLElement) hold.held.focus({ preventScroll: true });
				menu.asks = true;
			}
			const { activeElement } = document;
			const [, x, y] = menu.opened();
			node.removeAttribute("style");
			const is_at_place = x !== undefined && y !== undefined;
			// Before it's shown, as it gets the focus then, and the page scrolls to wherever it is.
			if (is_at_place) Object.assign(node.style, { positionArea: "none", margin: "0", left: "0", top: "0" });
			node.showPopover(owner instanceof HTMLElement && !is_at_place ? { source: owner } : {});
			// The browser gives the first item the focus. The menu says below which one gets it, if any.
			if (activeElement instanceof HTMLElement) activeElement.focus({ preventScroll: true });
			if (is_at_place) {
				const { width, height } = node.getBoundingClientRect();
				node.style.left = `${Math.max(0, Math.min(is_rtl ? x - width : x, innerWidth - width))}px`;
				node.style.top = `${Math.max(0, Math.min(y, innerHeight - height))}px`;
			}
		}
		for (const item of menu.items()) {
			const button = [...node.querySelectorAll("button")].find((one) => {
				const from = origin(one)?.from;
				return one.closest("menu") === node && from?.is === "item" && from.item.key === item.key;
			});
			const inner = button?.nextElementSibling;
			if (item.items && inner) show_menu(inner.id, menu.sub(item));
			if (menu.asks && menu.active === item.key) {
				menu.asks = false;
				button?.focus();
			}
		}
	}

	// What is done ---------------------------------------------------------------------------------------------------------

	/** @type {ReturnType<typeof setTimeout> | undefined} */
	let timer;
	// What follows from something that was done, or from time that has passed.
	function settle() {
		clearTimeout(timer);
		const wait = timers.run(performance.now());
		if (wait !== undefined) timer = setTimeout(settle, wait);
		asking.answer();
		// A menu that closes gives the focus back.
		if (is_due || opened.size > 0) update();
	}

	/**
	 * @template {keyof DocumentEventMap} K
	 * @param {K} type
	 * @param {(e: DocumentEventMap[K]) => void} act
	 */
	function on(type, act) {
		root.addEventListener(type, (e) => {
			if (is_updating) return;
			act(e);
			settle();
		}, { capture: true, signal });
	}

	/**
	 * @param {Element} node a `menu`
	 * @returns {menus.Menu | undefined}
	 */
	function menu_at(node) {
		const above = node.parentElement?.closest("menu");
		if (!above) return opened.get(node.id)?.menu;
		const menu = menu_at(above), from = origin(node.previousElementSibling)?.from;
		const item = menu?.items().find(({ key }) => from?.is === "item" && from.item.key === key);
		return item && menu?.sub(item);
	}

	/**
	 * What the item of a menu that node is in does, if it is there to be chosen.
	 * @param {EventTarget | null} node
	 */
	function item_at(node) {
		const at = origin(node);
		if (at?.from.is !== "item" || at.from.item.off) return undefined;
		const { key } = at.from.item;
		const above = at.node.closest("menu"), menu = above && menu_at(above);
		const item = menu?.items().find((one) => one.key === key);
		return item && menu?.item(item);
	}

	/**
	 * @param {Thing} owner
	 * @param {string} id of its element
	 * @param {string} before
	 * @param {[number, number]} [at]
	 */
	function open_menu(owner, id, before, at) {
		const menu = menu_of(`menu:${id}`, owner, before)?.menu;
		if (at) menu?.show_at(...at);
		else menu?.show();
	}

	// A browser that asks for the menu while the button is down would close it when the button comes up.
	/** @type {(() => void) | undefined} */
	let when_up;
	on("mouseup", () => {
		when_up?.();
		when_up = undefined;
	});
	/**
	 * What opens the menu there of what target belongs to, if that has one.
	 * @param {EventTarget | null} target
	 * @param {number} x
	 * @param {number} y
	 * @returns {{ node: Element, choose?: () => void, open: () => void } | undefined} node: what it belongs to
	 */
	function menu_for(target, x, y) {
		for (let at = origin(target); at; at = origin(at.node.parentElement)) {
			const { node, from } = at;
			if (from.is === "thing" && from.thing.kind === "field") return undefined;
			if (from.is === "row" && from.table.menu && from.table.list) {
				const { choice } = from.table.list.o, { table, before, id } = from, of = node.closest("table")?.id ?? "";
				return {
					node, choose: () => { if (!choice.has(id)) choice.only([id]); },
					open: () => open_menu(table, of, before, [x, y]),
				};
			}
			if (from.is === "thing" && from.thing.kind === "group" && from.thing.menu) {
				const { thing, before } = from;
				return { node, open: () => open_menu(thing, node.id, before, [x, y]) };
			}
		}
		if (!other_menu || !(target instanceof Element) || target.closest("menu") || !getSelection()?.isCollapsed) return undefined;
		return { node: target, open: () => other_menu(x, y) };
	}

	// Safari on iPhones and iPads sends no contextmenu for a long press (bugs.webkit.org/show_bug.cgi?id=213953), so it is
	// noticed here: after the time and within the distance (CSS pixels) of the system itself there, UILongPressGestureRecognizer's.
	// React Aria waits as long. Elsewhere the browser does it, after the time that the person has set.
	const HOLD_MS = 500, HOLD_NEAR = 10;
	// Only Safari there knows this property.
	const is_without_contextmenu = () => CSS.supports("-webkit-touch-callout", "none");
	// The finger that is down, or was a moment ago. held: what it has opened the menu of. Then it does nothing else.
	/** @type {{ x: number, y: number, held?: Element, timer?: ReturnType<typeof setTimeout> } | undefined} */
	let hold;
	function let_go() {
		clearTimeout(hold?.timer);
		hold = undefined;
	}
	/** @param {PointerEvent} e */
	function begin_hold({ target, clientX: x, clientY: y, pointerType, isPrimary }) {
		let_go();
		// With a second finger it is another gesture.
		if (pointerType !== "touch" || !isPrimary) return;
		/** @type {NonNullable<typeof hold>} */
		const one = { x, y };
		hold = one;
		if (!is_without_contextmenu() || (target instanceof Element && target.closest("menu")) || !menu_for(target, x, y)) return;
		one.timer = setTimeout(() => {
			// The page may have changed under the finger.
			const menu = target instanceof Element && target.isConnected ? menu_for(target, x, y) : undefined;
			if (!menu || is_updating) return;
			one.held = menu.node;
			menu.choose?.();
			menu.open();
			settle();
		}, HOLD_MS);
	}
	root.addEventListener("pointermove", ({ clientX, clientY }) => {
		if (hold && !hold.held && Math.hypot(clientX - hold.x, clientY - hold.y) > HOLD_NEAR) let_go();
	}, { capture: true, signal });
	// A browser that begins to scroll cancels it.
	for (const type of ["pointerup", "pointercancel"]) root.addEventListener(type, () => {
		const one = hold;
		if (!one?.held) return let_go();
		// What the browser makes of the press still follows: a click, and closing the menu, as the finger came up beside it.
		setTimeout(() => { if (hold === one) let_go(); }, 100);
	}, { capture: true, signal });
	root.addEventListener("touchend", (e) => { if (hold?.held && e.cancelable) e.preventDefault(); }, { capture: true, passive: false, signal });

	/**
	 * How it was pressed. A screen reader's press comes without a pointer; those of keys don't get here, as keydown took them.
	 * @param {MouseEvent} e
	 */
	function press_of(e) {
		const pointer = e instanceof PointerEvent ? e.pointerType : "mouse";
		return {
			x: 0, y: 0, w: 0, h: 0, count: e.detail, shift: e.shiftKey, ctrl: e.ctrlKey || e.metaKey,
			device: pointer || (e.detail === 0 ? "reader" : "mouse"),
		};
	}

	/**
	 * The row that a press there is one on: what is in it can be pressed by itself only if it's a control. A link leads to what the row stands for.
	 * @param {EventTarget | null} target
	 */
	function row_at(target) {
		for (let at = origin(target); at; at = origin(at.node.parentElement)) {
			const { node, from } = at;
			if (from.is === "row") return { node, from };
			if (from.is !== "thing" || !["group", "heading", "link", "picture", "text"].includes(from.thing.kind)) return undefined;
		}
		return undefined;
	}

	// A press beside an open menu only closes it, as in a window.
	let is_closing = false;
	// The button that a press began on, and where it was. What the press took the focus from can move it, and what others do.
	/** @type {{ node: Element, box: DOMRect } | undefined} */
	let pressed;
	on("pointerdown", (e) => {
		const { target } = e;
		is_by_key = false;
		const node = target instanceof Element ? target.closest("button") : null;
		pressed = node ? { node, box: node.getBoundingClientRect() } : undefined;
		const open = [...opened.values()].filter(({ menu }) => menu.open);
		is_closing = open.length > 0 && !(target instanceof Element && target.closest("menu"));
		if (!is_closing) return begin_hold(e);
		let_go();
		for (const { menu } of open) menu.hide();
	});
	on("mousedown", (e) => {
		if (is_closing || hold?.held) return e.preventDefault();
		const at = origin(e.target);
		if (at?.from.is === "item" && at.from.item.off) return e.preventDefault();
		// Shift and a second press would select text.
		const row = row_at(e.target);
		if (!row?.from.table.list || (!e.shiftKey && e.detail < 2)) return;
		e.preventDefault();
		if (row.node instanceof HTMLElement) row.node.focus({ preventScroll: true });
	});
	on("click", (e) => {
		if (is_closing || hold?.held) {
			is_closing = false;
			e.preventDefault();
			return e.stopPropagation();
		}
		if (pressed && e.target instanceof Element && !pressed.node.contains(e.target) && e.target.contains(pressed.node)) {
			// The browser gives the click to what is around both places.
			const { left, right, top, bottom } = pressed.box, { clientX: x, clientY: y } = e;
			if (pressed.node instanceof HTMLElement && x >= left && x < right && y >= top && y < bottom) return pressed.node.click();
		}
		const from = origin(e.target)?.from;
		const row = row_at(e.target);
		if (row) {
			// With these keys, a link is the browser's.
			const is_link = from?.is === "thing" && from.thing.kind === "link";
			if (is_link && (e.ctrlKey || e.metaKey || e.altKey)) return;
			if (is_link) e.preventDefault();
			row.from.table.list?.row(row.from.id).press?.(press_of(e));
		} else if (from?.is === "item") {
			// The menu says whether its submenu is open.
			if (from.item.items) e.preventDefault();
			item_at(e.target)?.press?.(press_of(e));
		} else if (from?.is === "thing" && from.thing.kind === "button" && !from.thing.off) press_button(e, from.thing);
		else {
			const at = plane_at(e.target);
			if (at) press_on(at, e, press_of(e));
		}
	});
	/**
	 * @param {Event} e
	 * @param {Thing & { kind: "button" }} button
	 */
	function press_button(e, button) {
		button.press?.();
		if (!button.menu) return;
		// The browser would open it as well.
		e.preventDefault();
		const at = origin(e.target);
		if (at?.from.is === "thing") open_menu(button, at.node.id, at.from.before);
	}
	/** @type {{ node: Element | undefined, is: Is | undefined, x: number, y: number }} */
	let over = { node: undefined, is: undefined, x: 0, y: 0 };
	root.addEventListener("pointermove", (e) => {
		const { x: from_x, y: from_y } = over;
		Object.assign(over, { x: e.clientX, y: e.clientY });
		const open = e.pointerType === "touch" ? [] : [...root.querySelectorAll("menu:popover-open")];
		if (open.length === 0 && !over.is) return;
		const is = open.length > 0 ? item_at(e.target) : undefined, node = is && origin(e.target)?.node;
		if (node !== over.node) over.is?.left?.();
		Object.assign(over, { node, is });
		// What was moved by something else may lie there without having been entered.
		const there = node !== undefined && origin(document.elementFromPoint(from_x, from_y))?.node === node;
		const above = open.map((menu) => {
			const { x, y, width: w, height: h } = menu.getBoundingClientRect();
			return { x, y, w, h };
		});
		if (node && is?.entered) {
			const { x, y } = node.getBoundingClientRect();
			is.entered({ x: e.clientX, y: e.clientY, in_x: e.clientX - x, in_y: e.clientY - y, above, there });
		}
		settle();
	});
	on("contextmenu", (e) => {
		if (hold?.held) return e.preventDefault();
		const menu = menu_for(e.target, e.clientX, e.clientY);
		if (!menu) return;
		e.preventDefault();
		menu.choose?.();
		if (hold) {
			clearTimeout(hold.timer);
			hold.held = menu.node;
		} else if (e.buttons) {
			when_up = menu.open;
			return;
		}
		menu.open();
	});
	// The browser has opened or closed a menu by itself. It takes no other changes before it is done with that.
	on("toggle", ({ target: node }) => {
		if (!(node instanceof HTMLElement) || node.localName !== "menu") return;
		const is_open = node.matches(":popover-open");
		const owner = origin(node.previousElementSibling)?.from;
		if (is_open && owner?.is === "thing") menu_of(node.id, owner.thing, owner.before);
		const menu = menu_at(node);
		// The finger that opened it came up beside it. It is shown again, if it isn't yet.
		if (!is_open && hold?.held) return;
		if (!is_open) menu?.hide();
		else if (menu && !menu.open) menu.show();
	});

	// The rest of the page follows in the next frame: Firefox brings the caret into view only after this event, and scrolls
	// anywhere if the page is another one by then.
	root.addEventListener("keydown", (e) => {
		const field = e.target instanceof HTMLInputElement ? field_of(e.target) : undefined;
		if (field && e.target instanceof HTMLInputElement && is_typing(key_of(e), false, field.can_change())) port.uncover(e.target);
	});
	root.addEventListener("input", ({ target }) => {
		const field = field_of(target);
		if (!field || !(target instanceof HTMLInputElement || target instanceof HTMLTextAreaElement)) return;
		port.uncover(target);
		// What follows may be a timer, such as that of a search.
		requestAnimationFrame(settle);
		is_due = true;
		field.on.text = target.value;
		field.touched();
	});
	/** What was selected and seen in the fields as they lost the focus. @type {WeakMap<HTMLTextAreaElement, { value: string, from: number, to: number, direction: "forward" | "backward" | "none", top: number, across: number }>} */
	const left = new WeakMap();
	on("focusout", ({ target }) => {
		if (target instanceof HTMLTextAreaElement) left.set(target, { value: target.value, from: target.selectionStart, to: target.selectionEnd, direction: target.selectionDirection, top: target.scrollTop, across: target.scrollLeft });
		if (target instanceof Element) leave(target);
		const from = origin(target)?.from;
		// Firefox also takes the focus away as it leaves the page, which isn't the person going elsewhere in it.
		const is_here = document.hasFocus() && document.visibilityState === "visible";
		if (from?.is === "thing" && from.thing.kind === "field" && is_here) from.thing.done?.("left");
	});
	on("focusin", ({ target }) => {
		// Chrome puts the caret at the start of a field that gets the focus back as a dialog closes.
		const was = target instanceof HTMLTextAreaElement && left.get(target);
		if (was && target.selectionEnd === 0 && was.value === target.value) {
			target.setSelectionRange(was.from, was.to, was.direction);
			target.scrollTop = was.top;
			target.scrollLeft = was.across;
		}
		if (target instanceof HTMLElement && target.localName === "figure") {
			const el = plane_at(target)?.el;
			el?.plane.is(el).focused?.(true, is_by_key);
		}
		const from = origin(target)?.from;
		const el = from?.is === "row" ? from.table : from?.is === "thing" && from.thing.kind === "table" ? from.thing : undefined;
		el?.list?.grid().focused?.(true, is_by_key);
		item_at(target)?.focused?.(true, is_by_key);
	});
	// What the browser shows already is taken back; the description says whether it is so.
	on("change", ({ target }) => {
		const from = origin(target)?.from;
		if (from?.is === "one") {
			from.of.set(from.key);
			reader.told(reader);
		} else if (from?.is !== "thing") return;
		else if (from.thing.kind === "check" && target instanceof HTMLInputElement) {
			const { checked } = target;
			target.checked = from.thing.checked === "true";
			from.thing.set(checked);
		} else if (from.thing.kind === "one_of" && target instanceof HTMLSelectElement) {
			const { value } = target;
			target.value = from.thing.value ?? "";
			from.thing.set(value);
		}
	});
	on("toggle", ({ target }) => {
		const from = origin(target)?.from;
		if (from?.is !== "thing" || from.thing.kind !== "unfold" || !(target instanceof HTMLDetailsElement)) return;
		if (target.open !== from.thing.open) from.thing.set(target.open);
	});
	on("cancel", (e) => {
		const from = origin(e.target)?.from;
		if (from?.is !== "dialog") return;
		e.preventDefault();
		from.dialog.close();
	});

	/**
	 * Hands a key to what has the focus, and on to what is around that. Whether anybody took it.
	 * @param {EventTarget | null} target
	 * @param {Key} key
	 */
	function press_key(target, key) {
		const menu = target instanceof Element && target.closest("menu");
		if (menu) return menu_at(menu)?.is().key?.(key) ?? false;
		for (let at = origin(target); at; at = origin(at.node.parentElement)) {
			const { thing, before } = at.from.is === "thing" ? at.from : { thing: undefined, before: "" };
			if (thing?.kind === "field") {
				const { done, field } = thing;
				if (done && (key.key === "escape" || (key.key === "enter" && !field.has_lines() && !key.again))) {
					done(key.key);
					return true;
				}
				if (is_typing(key, field.has_lines(), field.can_change())) return false;
			} else if (thing?.kind === "table") {
				const by = steps_of(at.node.id, thing, key.key ?? "");
				const by_then = () => steps_of(at.node.id, thing, key.key ?? "");
				if (thing.list?.grid().key?.(by === undefined ? key : { ...key, by, by_then })) return true;
			} else if (thing?.kind === "button" && thing.menu && !thing.off && (key.key === "up" || key.key === "down")) {
				return menu_of(`menu:${at.node.id}`, thing, before)?.menu.button().key?.(key) ?? false;
			} else if (thing?.kind === "plane") {
				if (at.node instanceof HTMLElement && key_on(at.node, thing, key)) return true;
				if (!key.ctrl && !key.alt && !key.super && has_way(at.node, key.key ?? "")) return false;
			} else if (thing && (key.key === "enter" || key.key === "space")) return key.again;
		}
		const wanted = (key.ctrl ? "ctrl+" : "") + (key.alt ? "alt+" : "") + (key.shift ? "shift+" : "") + (key.super ? "super+" : "") + key.key;
		// Also taken if the button is off: a browser would undo in a field that somebody was in before.
		let is_known = false;
		for (const node of (root.querySelector("dialog:modal") ?? root).querySelectorAll("[aria-keyshortcuts]")) {
			const from = origin(node)?.from;
			if (from?.is !== "thing" || from.thing.kind !== "button" || !from.thing.keys?.includes(wanted)) continue;
			is_known = true;
			if (from.thing.off) continue;
			from.thing.press?.();
			break;
		}
		return is_known;
	}

	/**
	 * How many items further the key goes in that table.
	 * @param {string} id
	 * @param {Table} el
	 * @param {string} key
	 */
	function steps_of(id, el, key) {
		const rows = tables.get(id)?.rows;
		if (!rows || !el.list || !/^(up|down|left|right|page_up|page_down)$/.test(key)) return undefined;
		const { active } = el.list.grid();
		const index = active === undefined ? 0 : el.source.index_of(active)[0] ?? 0;
		return steps(key, rows.across, is_rtl, rows.seen(), index, el.source.count());
	}

	on("keydown", (e) => {
		is_by_key = true;
		// A press leaves a caret in the text. If that text is gone since, Firefox takes the focus from the line at an arrow key
		// that nobody uses.
		const selection = getSelection();
		if (origin(e.target)?.from.is === "row" && selection?.isCollapsed) selection.removeAllRanges();
		if (!e.isComposing && press_key(e.target, key_of(e))) e.preventDefault();
	});

	// The person may have been faster than this script. The program hears of it as if it were done now.
	const done = [...root.querySelectorAll("input, textarea, select, details, menu:popover-open")].flatMap((node) => redo(node) ?? []);
	update();
	for (const again of done) again();
	settle();
	root.addEventListener("scroll", noted, { capture: true, passive: true, signal });
	listen_to_planes(root, signal, settle);
	document.addEventListener("selectionchange", noted, { signal });
	for (const type of ["pointerdown", "keydown"]) root.addEventListener(type, () => wanted = undefined, { capture: true, signal });
	return {
		keep,
		open_menu(id, x, y) {
			const at = origin(document.getElementById(id));
			if (at?.from.is === "thing") open_menu(at.from.thing, id, at.from.before, [x, y]);
		},
	};
}

/** Which frames are looked after already. @type {WeakSet<HTMLIFrameElement>} */
const fitted = new WeakSet();
/**
 * Has a frame that doesn't fill the page be as high as the document in it, as far as the style sheet lets it.
 * @param {HTMLIFrameElement} frame
 */
function fit(frame) {
	if (fitted.has(frame) || frame.matches("main > iframe")) return;
	fitted.add(frame);
	const watcher = new ResizeObserver(([entry]) => {
		const height = entry?.target.getBoundingClientRect().height;
		if (height) frame.style.height = `${Math.ceil(height)}px`;
	});
	const watch = () => {
		watcher.disconnect();
		const root = frame.contentDocument?.documentElement;
		if (root) watcher.observe(root);
	};
	frame.addEventListener("load", watch);
	watch();
}

/**
 * What does again what the person has done to that element of the HTML, if anything.
 * @param {Element} node
 * @returns {(() => void) | undefined}
 */
function redo(node) {
	/** @param {string} type */
	const tell = (type) => node.dispatchEvent(new Event(type, { bubbles: true }));
	if (node instanceof HTMLInputElement && ["checkbox", "radio"].includes(node.type)) {
		const { checked } = node;
		if (checked !== node.defaultChecked && (checked || node.type === "checkbox")) return () => {
			node.checked = checked;
			tell("change");
		};
	} else if (node instanceof HTMLInputElement || node instanceof HTMLTextAreaElement) {
		const { value, selectionStart, selectionEnd } = node;
		if (value !== node.defaultValue) return () => {
			node.value = value;
			node.setSelectionRange(selectionStart, selectionEnd);
			tell("input");
		};
	} else if (node instanceof HTMLSelectElement) {
		const { value } = node;
		if (node.selectedOptions[0]?.defaultSelected === false) return () => {
			node.value = value;
			tell("change");
		};
	} else if (node instanceof HTMLDetailsElement) {
		const { open } = node;
		return () => node.open = open;
	} else return () => tell("toggle");
	return undefined;
}
