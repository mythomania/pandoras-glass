// The planes on the page (ui/things.js, Plane). The browser scrolls them; how large one is shown is said by ui/plane.js, as in a window,
// and also what is seen of it once that has changed.
import * as changes from "./things/changes.js";
import { plane_style } from "./ui/markup.js";
import { origin } from "./match.js";
import { Over } from "./drawings/over.js";
import { Part, Tiles } from "./tiles.js";
/** @import { Key, Press } from "./ui/control.js" */
/** @import { At } from "./ui/place.js" */
/** @import { Kept } from "./ui/kept.js" */
/** @import { Plane } from "./ui/things.js" */
/** @import { Stepped } from "./picture/stepped.js" */

/**
 * The plane that something is on, and its element.
 * @param {EventTarget | null} target
 * @returns {{ node: HTMLElement, el: Plane } | undefined}
 */
export function plane_at(target) {
	const node = target instanceof Element ? target.closest("figure") : null, from = origin(node)?.from;
	return node && from?.is === "thing" && from.thing.kind === "plane" ? { node, el: from.thing } : undefined;
}

/**
 * Whether the browser can scroll it for that key.
 * @param {Element} node
 * @param {string} key
 */
export function has_way(node, key) {
	const { scrollLeft: x, scrollTop: y, clientWidth, clientHeight, scrollWidth, scrollHeight } = node;
	const across = Math.abs(x), is_rtl = document.dir === "rtl", more = across + clientWidth < scrollWidth - 1;
	switch (key) {
		case "up": case "page_up": case "home": return y > 0;
		case "down": case "page_down": case "end": return y + clientHeight < scrollHeight - 1;
		case "left": return is_rtl ? more : across > 0;
		case "right": return is_rtl ? across > 0 : more;
		default: return false;
	}
}

/**
 * stepped: those that are there in tiles, by the names that pages have for them. share: as picture/stepped.js has it; when something that it read has changed, it's drawn again.
 * @typedef {{ stepped: ((name: string) => Stepped<string> | undefined) | undefined, share: () => number, pictures?: import("./ui/markup.js").Options["pictures"] }} Pictures
 */

export class Planes {
	#kept;
	#soon;
	// at: where it was when it was as wide as that. seen: the part that was drawn, of what is drawn only where it's seen.
	/** @type {Map<HTMLElement, { reader: changes.Reader, style: string, at: Place | undefined, wide: number, tiles: Tiles | Part | undefined, drawn: string, seen: Box | undefined }>} */
	#all = new Map();
	#sizes;
	#pictures;
	#root;
	#prefix;

	/**
	 * @param {HTMLElement} root
	 * @param {string} prefix what the ids in it begin with
	 * @param {AbortSignal | undefined} signal
	 * @param {Kept} kept
	 * @param {() => void} soon to be called when update() has something to do
	 * @param {Pictures} pictures
	 */
	constructor(root, prefix, signal, kept, soon, pictures) {
		this.#root = root;
		this.#prefix = prefix;
		this.#kept = kept;
		this.#soon = soon;
		this.#pictures = pictures;
		this.#sizes = new ResizeObserver((entries) => {
			for (const { target } of entries) if (target instanceof HTMLElement && target.isConnected) this.#put(target, true);
		});
		root.addEventListener("scroll", ({ target }) => {
			const known = target instanceof HTMLElement ? this.#all.get(target) : undefined, on = known && target instanceof HTMLElement ? target.firstElementChild : null;
			if (known && on && target instanceof HTMLElement && Math.abs(on.getBoundingClientRect().width - known.wide) < 0.5) known.at = place_of(target, on);
			if (known && target instanceof HTMLElement) known.tiles?.draw(target);
			const el = known?.seen && target instanceof HTMLElement ? plane_at(target)?.el : undefined;
			if (el && target instanceof HTMLElement) this.#draw(target, el);
		}, { capture: true, passive: true, signal });
	}

	/** Brings all of them up to date. */
	update() {
		for (const [node] of this.#all) {
			if (node.isConnected) continue;
			this.#all.get(node)?.tiles?.stop();
			this.#all.delete(node);
			this.#sizes.unobserve(node);
		}
		for (const node of this.#root.querySelectorAll("figure")) {
			const known = this.#all.get(node), at = plane_at(node);
			if (!at) continue;
			if (!known || known.reader.changed || known.style !== plane_style(at.el, this.#pictures.pictures)) {
				this.#put(node);
				if (!known) this.#sizes.observe(node);
			} else this.#draw(node, at.el);
		}
	}

	/**
	 * @param {HTMLElement} node
	 * @param {boolean} [is_resized] the browser has scrolled it already, if there is less of it now
	 */
	#put(node, is_resized = false) {
		const el = plane_at(node)?.el, on = node.firstElementChild;
		if (!el || !on) return;
		let known = this.#all.get(node);
		/** @type {At | undefined} */
		const before = known ? is_resized ? known.at : undefined : this.#kept.place(node.id.slice(this.#prefix.length));
		if (!known) this.#all.set(node, known = { reader: changes.reader(this.#soon), style: "", at: undefined, wide: 0, tiles: undefined, drawn: "", seen: undefined });
		const { x = 0, offset: y } = before ?? place_of(node, on);
		const { plane } = el, style = plane_style(el, this.#pictures.pictures);
		const { stepped, share } = this.#pictures, of = el.picture === undefined ? undefined : stepped?.(el.picture);
		if (known.tiles?.of !== of) {
			known.tiles?.stop();
			known.tiles = of && ("address" in of ? new Part(of) : new Tiles(of, share));
		}
		changes.reading(known.reader, () => (plane.changes.read("wanted"), plane.follow(el), of?.changes.read(""), of && share(), true));
		if (known.style !== style) node.style.cssText = known.style = style;
		// Its bars take up room, and are there as long as it is so large.
		const { width, height } = node.getBoundingClientRect(), { offsetWidth, offsetHeight, clientWidth, clientHeight } = node;
		// To the fraction, which clientWidth hasn't.
		const room = { w: width - offsetWidth + clientWidth, h: height - offsetHeight + clientHeight };
		const [, top, start] = plane.put(el.w, el.h, room, document.dir === "rtl", x, y);
		const left = Math.max(0, -start) * (document.dir === "rtl" ? -1 : 1), down = Math.max(0, -top);
		if (Math.abs(node.scrollLeft - left) >= 1 || Math.abs(node.scrollTop - down) >= 1) node.scrollTo({ left, top: down, behavior: "instant" });
		stand(node, el);
		known.at = place_of(node, on);
		known.wide = on.getBoundingClientRect().width;
		known.tiles?.draw(node);
		this.#draw(node, el);
		if (plane.asks) {
			plane.asks = false;
			node.focus({ preventScroll: true });
		}
	}

	/**
	 * What lies over the picture, and the pointer of the tool in use, which a finger would scroll away from.
	 * @param {HTMLElement} node
	 * @param {Plane} el
	 */
	#draw(node, el) {
		const { hand } = el.plane, known = this.#all.get(node), cursor = hand ? (el.plane.pointer ?? hand.cursor(undefined) ?? "").replace("_", "-") : "";
		if (node.style.cursor !== cursor) node.style.cursor = cursor;
		const touch = hand ? "none" : "";
		if (node.style.touchAction !== touch) node.style.touchAction = touch;
		const svg = el.over && node.querySelector(":scope > span > svg");
		if (!svg || !el.over || !known) return;
		const { width: w, height: h } = svg.getBoundingClientRect(), key = `${el.over.version} ${w} ${h} ${svg.childElementCount}`;
		const visible = el.over.parted ? seen_of(node, svg) : undefined;
		if (w === 0 || known.drawn === key && (!visible || known.seen && holds(known.seen, visible))) return;
		// Half as much again on each side, so that it isn't drawn for every step while it's scrolled.
		const seen = visible && { x: visible.x - visible.w / 2, y: visible.y - visible.h / 2, w: 2 * visible.w, h: 2 * visible.h };
		known.seen = seen;
		const list = new Over();
		/** @type {any} */ (el.over.draw)(list, w, h, undefined, { seen, scale: devicePixelRatio });
		svg.setAttribute("viewBox", `0 0 ${w} ${h}`);
		list.put(svg);
		known.drawn = `${el.over.version} ${w} ${h} ${svg.childElementCount}`;
	}

	/** Where each is goes into what is kept. */
	keep() {
		for (const [node] of this.#all) {
			const on = node.firstElementChild;
			if (!on || !node.isConnected) continue;
			this.#kept.place(node.id.slice(this.#prefix.length)).set(place_of(node, on));
			this.#kept.let_go(node.id.slice(this.#prefix.length));
		}
	}
}

/** @typedef {{ x: number, y: number, w: number, h: number }} Box */

/** @param {Box} a @param {Box} b */
const holds = (a, b) => a.x <= b.x && a.y <= b.y && a.x + a.w >= b.x + b.w && a.y + a.h >= b.y + b.h;

/**
 * Which part of it is seen.
 * @param {HTMLElement} node
 * @param {Element} on
 * @returns {Box}
 */
function seen_of(node, on) {
	const all = on.getBoundingClientRect(), around = node.getBoundingClientRect();
	return { x: around.left + node.clientLeft - all.left, y: around.top + node.clientTop - all.top, w: node.clientWidth, h: node.clientHeight };
}

/** @typedef {At & { x: number }} Place */

/**
 * As in a window: where it begins from the top, and from the side where the person begins to read.
 * @param {HTMLElement} node
 * @param {Element} on
 * @returns {Place}
 */
function place_of(node, on) {
	const all = on.getBoundingClientRect(), around = node.getBoundingClientRect(), left = around.left + node.clientLeft;
	const x = document.dir === "rtl" ? left + node.clientWidth - all.right : all.left - left;
	return { index: 1, offset: all.top - around.top - node.clientTop, x };
}

/**
 * Tells it where it is, as the browser may have scrolled it.
 * @param {HTMLElement} node
 * @param {Plane} el
 */
function stand(node, el) {
	const { left, top } = node.getBoundingClientRect(), all = (node.firstElementChild ?? node).getBoundingClientRect();
	el.plane.stands(all.left - left - node.clientLeft, all.top - top - node.clientTop);
}

/**
 * Whether it has taken the key.
 * @param {HTMLElement} node
 * @param {Plane} el
 * @param {Key} key
 */
export function key_on(node, el, key) {
	stand(node, el);
	return el.plane.is(el).key?.(key) ?? false;
}

// The pointer that was put down on one last.
/** @type {{ node: HTMLElement, id: number, from: PointerEvent, moved: boolean, up: boolean, is_hand: boolean } | undefined} */
let held;
/** The press before that, for those that follow at once. */
let last = { time: 0, x: 0, y: 0, count: 0 };
/** How soon and how close a press has to come to count as the next one of a double click (ms, pixels). */
const AGAIN_MS = 500, AGAIN_AT = 5;

/**
 * Tells the tool in use what the pointer does. Whether it took it.
 * @param {{ node: HTMLElement, el: Plane }} at
 * @param {"press" | "move" | "release"} is
 * @param {PointerEvent} e
 */
function hand_on({ node, el }, is, e) {
	const [x, y] = inside(node, e);
	stand(node, el);
	return el.plane.is(el).point?.({ is, button: is === "press" ? "left" : undefined, x, y, w: node.clientWidth, h: node.clientHeight, dx: 0, dy: 0, count: last.count, shift: e.shiftKey, ctrl: e.ctrlKey || e.metaKey, device: e.pointerType }) ?? false;
}

/**
 * Something on it was pressed, if the pointer didn't move it.
 * @param {{ node: HTMLElement, el: Plane }} at
 * @param {MouseEvent} e
 * @param {Press} press
 */
export function press_on({ node, el }, e, press) {
	const on = node.firstElementChild, [x, y] = inside(node, e);
	if (held?.moved || held?.is_hand || !on || x >= node.clientWidth || y >= node.clientHeight) return;
	stand(node, el);
	el.plane.is(el).press?.({ ...press, x, y, w: node.clientWidth, h: node.clientHeight });
}

// How far a pointer moves before it is a drag, as in ui/input.lua.
/** @type {Record<string, number>} */
const SLOP = { mouse: 4, pen: 6, touch: 10 };

/**
 * Has them made larger and smaller, and moved with the pointer.
 * @param {HTMLElement} root
 * @param {AbortSignal | undefined} signal
 * @param {() => void} settle called after something was done
 */
export function listen_to_planes(root, signal, settle) {
	root.addEventListener("wheel", (e) => {
		// Browsers also say so of two fingers on a touchpad.
		const at = e.ctrlKey ? plane_at(e.target) : undefined;
		if (!at) return;
		e.preventDefault();
		at.el.plane.is(at.el).zoom?.(e.deltaY, ...inside(at.node, e));
		settle();
	}, { capture: true, passive: false, signal });

	root.addEventListener("pointerdown", (e) => {
		if (held && !held.up && held.id !== e.pointerId) return give_up();
		held = undefined;
		const at = plane_at(e.target);
		// A finger scrolls it by itself, as long as it has nothing to draw.
		if (!at || e.button !== 0 || (e.pointerType === "touch" && !at.el.plane.gives() && !at.el.plane.hand)) return;
		const [x, y] = inside(at.node, e);
		// Not on its bars.
		if (x < 0 || y < 0 || x >= at.node.clientWidth || y >= at.node.clientHeight) return;
		held = { node: at.node, id: e.pointerId, from: e, moved: false, up: false, is_hand: at.el.plane.hand !== undefined };
		if (!held.is_hand) return;
		const is_again = e.timeStamp - last.time < AGAIN_MS && Math.abs(e.clientX - last.x) < AGAIN_AT && Math.abs(e.clientY - last.y) < AGAIN_AT;
		last = { time: e.timeStamp, x: e.clientX, y: e.clientY, count: is_again ? last.count + 1 : 1 };
		at.node.setPointerCapture(e.pointerId);
		hand_on(at, "press", e);
		settle();
	}, { capture: true, signal });
	/**
	 * @param {HTMLElement} node
	 * @param {PointerEvent} e
	 * @param {boolean} start
	 * @param {boolean} [ends]
	 */
	function drag(node, e, start, ends = false) {
		const el = plane_at(node)?.el, [x, y] = inside(node, e);
		if (!el) return;
		stand(node, el);
		el.plane.is(el).drag?.({ x, y, w: node.clientWidth, h: node.clientHeight, start, ends, ctrl: e.ctrlKey, device: e.pointerType });
		settle();
	}
	// A second finger came, or the browser took the pointer away.
	function give_up() {
		if (!held || held.up) return;
		held.up = true;
		plane_at(held.node)?.el.plane.let_go();
		settle();
	}
	root.addEventListener("pointermove", (e) => {
		if (held?.id !== e.pointerId || held.up) {
			const at = e.pointerType === "touch" ? undefined : plane_at(e.target);
			if (at?.el.plane.hand && !hand_on(at, "move", e)) settle();
			return;
		}
		const { node, from } = held;
		if (held.is_hand) {
			const el = plane_at(node)?.el;
			// Those that the browser has joined into this one, so that a fast line stays round.
			if (el) for (const one of e.getCoalescedEvents?.().slice(0, -1) ?? []) hand_on({ node, el }, "move", one);
			if (el) hand_on({ node, el }, "move", e);
			return settle();
		}
		if (!held.moved) {
			// Until then what lies under the pointer is pressed.
			if (Math.max(Math.abs(e.clientX - from.clientX), Math.abs(e.clientY - from.clientY)) < (SLOP[e.pointerType] ?? 4)) return;
			held.moved = true;
			node.setPointerCapture(e.pointerId);
			drag(node, from, true);
		}
		drag(node, e, false);
	}, { capture: true, signal });
	root.addEventListener("pointerup", (e) => {
		if (held?.id !== e.pointerId || held.up) return;
		held.up = true;
		const el = plane_at(held.node)?.el;
		if (held.is_hand && el) {
			hand_on({ node: held.node, el }, "release", e);
			return settle();
		}
		if (held.moved) drag(held.node, e, false, true);
	}, { capture: true, signal });
	root.addEventListener("pointercancel", (e) => { if (held?.id === e.pointerId) give_up(); }, { capture: true, signal });
	// The browser would carry the picture away.
	root.addEventListener("dragstart", (e) => { if (plane_at(e.target)) e.preventDefault(); }, { capture: true, signal });

	// Two fingers. How far apart they are, and where their middle is.
	/** @type {{ apart: number, x: number, y: number } | undefined} */
	let pinch;
	/**
	 * @param {HTMLElement} node
	 * @param {TouchList} touches
	 */
	function between(node, { 0: a, 1: b }) {
		if (!a || !b) return undefined;
		const [x, y] = inside(node, { clientX: (a.clientX + b.clientX) / 2, clientY: (a.clientY + b.clientY) / 2 });
		return { apart: Math.max(1, Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY)), x, y };
	}
	for (const type of /** @type {const} */ (["touchstart", "touchend", "touchcancel"])) root.addEventListener(type, ({ target, touches }) => {
		const at = plane_at(target);
		pinch = at && touches.length === 2 ? between(at.node, touches) : undefined;
	}, { capture: true, passive: true, signal });
	root.addEventListener("touchmove", (e) => {
		const at = plane_at(e.target), before = pinch;
		if (!at || !before || e.touches.length !== 2) return;
		if (e.cancelable) e.preventDefault();
		pinch = between(at.node, e.touches);
		if (!pinch) return;
		const { plane } = at.el;
		plane.by(pinch.apart / before.apart, pinch.x, pinch.y);
		plane.move(before.x - pinch.x, before.y - pinch.y);
		settle();
	}, { capture: true, passive: false, signal });
}

/**
 * Where a pointer is in what is seen of the plane.
 * @param {HTMLElement} node
 * @param {{ clientX: number, clientY: number }} e
 * @returns {[number, number]}
 */
function inside(node, { clientX, clientY }) {
	const { left, top } = node.getBoundingClientRect();
	return [clientX - left - node.clientLeft, clientY - top - node.clientTop];
}
