// Documents that the program draws itself (ui/things.lua's `document`), each on the <canvas> that ui/markup.js has for it. Or it fills a <div> with elements. What it is and does is said as in a window (ui.control's Is): `point` hears the pointer and the wheel,
// and `zoom` Ctrl and the wheel. Two fingers move what is seen and make it larger, as a middle button and the wheel do.
import { origin } from "./match.js";

/** @typedef {{ is: "press" | "move" | "release" | "wheel", button: string | undefined, x: number, y: number, w: number, h: number, dx: number, dy: number, count: number, shift: boolean, ctrl: boolean, device: string }} Pointing */
/** role: "document" if it isn't drawn: it puts elements into a <div>, which scrolls, and `point`, `zoom` and `wants` aren't called. */
/** @typedef {{ role?: string, point?: (p: Pointing) => boolean, zoom?: (dy: number, x: number, y: number) => void, focused?: () => void, asks?: boolean }} Is */
/** put(node): draws on it from now on. wants(w, h): it has this size, in device pixels. @typedef {{ is: () => Is, put: (node: any) => void, wants: (w: number, h: number) => void }} Surface */
/** @typedef {(name: string) => Surface | undefined} Find */

const BUTTONS = ["left", "middle", "right"];
/** What the wheel's 1 is worth: `zoom` has 1 % for each. */
const factor = (/** @type {number} */ by) => -Math.log(by) / Math.log(1.01);

export class Drawn {
	#root;
	#find;
	/** @type {Map<HTMLElement, Surface>} */
	#all = new Map();
	#sizes;

	/**
	 * @param {HTMLElement} root
	 * @param {Find} find
	 * @param {() => void} settle called after something was done
	 * @param {AbortSignal | undefined} signal
	 */
	constructor(root, find, settle, signal) {
		this.#root = root;
		this.#find = find;
		this.#sizes = new ResizeObserver((entries) => { for (const { target } of entries) if (target instanceof HTMLCanvasElement) this.#measure(target); });
		signal?.addEventListener("abort", () => this.#sizes.disconnect());
		this.#listen(settle, signal);
	}

	/** @param {HTMLCanvasElement} node */
	#measure(node) {
		const { width, height } = node.getBoundingClientRect();
		if (width > 0 && height > 0) this.#all.get(node)?.wants(Math.round(width * devicePixelRatio), Math.round(height * devicePixelRatio));
	}

	update() {
		for (const node of this.#all.keys()) if (!node.isConnected) {
			this.#all.delete(node);
			this.#sizes.unobserve(node);
		}
		for (const node of /** @type {NodeListOf<HTMLElement>} */ (this.#root.querySelectorAll("canvas, div[role=document]"))) {
			const from = origin(node)?.from, surface = from?.is === "thing" && from.thing.kind === "document" ? this.#find(from.thing.document) : undefined;
			if (!surface) continue;
			if (this.#all.get(node) !== surface) {
				this.#all.set(node, surface);
				surface.put(node);
				if (node instanceof HTMLCanvasElement) this.#sizes.observe(node);
			}
			const is = surface.is();
			if (is.asks) {
				node.focus({ preventScroll: true });
				is.focused?.();
			}
		}
	}

	/** @param {() => void} settle @param {AbortSignal | undefined} signal */
	#listen(settle, signal) {
		const root = this.#root;
		/** Those that are down on a canvas. @type {Map<number, PointerEvent>} */
		const down = new Map();
		/** What has taken the pointer, and where that was last. @type {{ node: HTMLCanvasElement, x: number, y: number } | undefined} */
		let held;
		/** @type {{ apart: number, x: number, y: number } | undefined} */
		let pinch;
		/** @param {EventTarget | null} target */
		const at = (target) => target instanceof HTMLCanvasElement && this.#all.has(target) ? target : undefined;
		/**
		 * @param {HTMLCanvasElement} node
		 * @param {Pointing["is"]} is
		 * @param {string | undefined} button
		 * @param {{ clientX: number, clientY: number, detail?: number, shiftKey?: boolean, ctrlKey?: boolean, metaKey?: boolean, pointerType?: string }} e
		 */
		const tell = (node, is, button, e) => {
			const { left, top, width: w, height: h } = node.getBoundingClientRect(), x = e.clientX - left, y = e.clientY - top;
			const dx = held ? x - held.x : 0, dy = held ? y - held.y : 0;
			const takes = this.#all.get(node)?.is().point?.({ is, button, x, y, w, h, dx, dy, count: e.detail || 1, shift: e.shiftKey === true, ctrl: e.ctrlKey === true || e.metaKey === true, device: e.pointerType ?? "touch" }) ?? false;
			if (is === "press" && takes) held = { node, x, y };
			else if (is === "release") held = undefined;
			else if (held) Object.assign(held, { x, y });
			if (is !== "move" || takes) settle();
			return takes;
		};
		const between = () => {
			const [a, b] = [...down.values()];
			return a && b && { apart: Math.max(1, Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY)), clientX: (a.clientX + b.clientX) / 2, clientY: (a.clientY + b.clientY) / 2 };
		};
		/** @param {PointerEvent} e */
		const lift = (e) => {
			if (!down.delete(e.pointerId)) return;
			if (held) tell(held.node, "release", undefined, e);
			pinch = undefined;
		};
		root.addEventListener("pointerdown", (e) => {
			const node = at(e.target);
			if (!node) return;
			if (e.pointerType !== "touch") down.clear();
			if (held) tell(held.node, "release", undefined, e);
			down.set(e.pointerId, e);
			const two = down.size === 2 ? between() : undefined;
			pinch = two && { apart: two.apart, x: two.clientX, y: two.clientY };
			if (two ? tell(node, "press", "middle", two) : down.size === 1 && tell(node, "press", BUTTONS[e.button], e)) node.setPointerCapture(e.pointerId);
		}, { signal });
		root.addEventListener("pointermove", (e) => {
			if (down.size === 0) {
				// As in a window: a view hears of the pointer before anything is pressed, and so how large it is, which `zoom` doesn't say.
				const over = at(e.target);
				if (over) tell(over, "move", undefined, e);
				return;
			}
			if (!down.has(e.pointerId) || !held) return;
			down.set(e.pointerId, e);
			const { node } = held, two = pinch && between();
			if (!pinch || !two) return void tell(node, "move", undefined, e);
			const { left, top } = node.getBoundingClientRect();
			tell(node, "move", undefined, two);
			this.#all.get(node)?.is().zoom?.(factor(two.apart / pinch.apart), two.clientX - left, two.clientY - top);
			pinch = { apart: two.apart, x: two.clientX, y: two.clientY };
			settle();
		}, { signal });
		root.addEventListener("pointerup", lift, { signal });
		root.addEventListener("pointercancel", lift, { signal });
		// The middle button would scroll the page.
		root.addEventListener("mousedown", (e) => { if (e.button === 1 && at(e.target)) e.preventDefault(); }, { signal });
		root.addEventListener("wheel", (e) => {
			const node = at(e.target), is = node && this.#all.get(node)?.is();
			if (!node || !is) return;
			const { left, top, width: w, height: h } = node.getBoundingClientRect(), x = e.clientX - left, y = e.clientY - top, by = e.deltaMode === 1 ? 16 : 1, dx = e.deltaX * by, dy = e.deltaY * by;
			if (e.ctrlKey) is.zoom?.(dy, x, y);
			// Without a use for it, the page scrolls.
			else if (!is.point?.({ is: "wheel", button: undefined, x, y, w, h, dx, dy, count: 1, shift: e.shiftKey, ctrl: e.metaKey, device: "mouse" })) return;
			e.preventDefault();
			settle();
		}, { capture: true, passive: false, signal });
	}
}
