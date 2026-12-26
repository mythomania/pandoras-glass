// The picture of a plane in tiles (picture/stepped.js): <img> elements in its <picture>, each of the tiles at its place, the coarser ones below. The browser decodes them,
// and forgets that again when it needs the room.
import * as steps from "./picture/steps.js";
import { viewer } from "./picture/stepped.js";
/** @import { Stepped } from "./picture/stepped.js" */
/** @import { Tile } from "./picture/steps.js" */

/** What of the original is seen: all of it, or only a part (web/pictures.js). @param {any} of @returns {{ x: number, y: number, width: number, height: number }} */
const seen_of = (of) => of.part ?? { x: 0, y: 0, width: of.width, height: of.height };

/** A part of a picture that the browser has as one file. The same as Tiles for planes.js. */
export class Part {
	of;
	#img = new Image();

	/** @param {any} of address: of all of it. part: what is seen of it */
	constructor(of) {
		this.of = of;
		this.#img.alt = "";
		this.#img.src = of.address;
	}

	/** @param {HTMLElement} node the figure */
	draw(node) {
		const inside = node.firstElementChild?.firstElementChild;
		if (inside?.localName !== "picture") return;
		if (this.#img.parentElement !== inside) inside.append(this.#img);
		const { width: w, height: h } = this.of, { x, y, width, height } = seen_of(this.of), by = inside.getBoundingClientRect().width / width;
		if (inside instanceof HTMLElement) inside.style.overflow = "clip";
		this.#img.style.cssText = `margin-left: ${-x * by}px; margin-top: ${-y * by}px; width: ${w * by}px; height: ${h * by}px`;
	}

	stop() {
		this.#img.remove();
	}
}

/** For so long nobody has zoomed when it's fetched what is needed then (ms). What is in between would be paid for, too. */
const RESTS_MS = 100;
/** More pixels for one of a page aren't worth what they cost over a line. */
const DENSEST = 2;

export class Tiles {
	of;
	#viewer;
	/** @type {Map<string, { img: HTMLImageElement, tile: Tile, is_decoded: boolean }>} */
	#all = new Map();
	#scale = 0;
	#rests = 0;

	/**
	 * @param {Stepped<string>} of
	 * @param {() => number} share
	 */
	constructor(of, share) {
		this.of = of;
		this.#viewer = viewer({ of, share, is_far: true });
	}

	/** @param {HTMLElement} node the figure */
	draw(node) {
		const on = node.firstElementChild, inside = on?.firstElementChild;
		if (inside?.localName !== "picture") return;
		const { of } = this, all = inside.getBoundingClientRect(), around = node.getBoundingClientRect();
		if (!all.width || !node.clientWidth) return;
		const part = seen_of(of), by = all.width / part.width, left = around.left + node.clientLeft - all.left, top = around.top + node.clientTop - all.top;
		const x = Math.max(0, left), y = Math.max(0, top);
		const seen = { x: part.x + x / by, y: part.y + y / by, w: (Math.min(all.width, left + node.clientWidth) - x) / by, h: (Math.min(all.height, top + node.clientHeight) - y) / by };
		if (seen.w <= 0 || seen.h <= 0) return;
		const scale = by * Math.min(DENSEST, devicePixelRatio);
		if (this.#scale && Math.abs(scale / this.#scale - 1) > 0.001) {
			clearTimeout(this.#rests);
			this.#rests = setTimeout(() => {
				this.#rests = 0;
				if (node.isConnected) this.draw(node);
			}, RESTS_MS);
		}
		this.#scale = scale;
		const [pieces, is_all] = this.#viewer.look(seen, scale, 0, this.#rests !== 0);
		// Two that can be seen through can't lie on each other, so all of them come together.
		const waits = of.has_alpha && !is_all, wanted = waits && this.#all.size ? [] : pieces.filter(({ tile }) => !waits || tile.step === of.last);
		const names = new Set(wanted.map(({ tile }) => steps.name(tile)));
		for (const { tile, image } of wanted) this.#add(inside, tile, image, () => this.#clear(names));
		// At whole pixels of the screen, so that two beside each other leave no line between them.
		const edge = (/** @type {number} */ from, /** @type {number} */ v) => Math.round((from + v * by) * devicePixelRatio) / devicePixelRatio - from;
		for (const { img, tile } of this.#all.values()) {
			const place = steps.place(of.width, of.height, tile), at = { ...place, x: place.x - part.x, y: place.y - part.y }, x0 = edge(all.left, at.x), y0 = edge(all.top, at.y);
			img.style.cssText = `margin-left: ${x0}px; margin-top: ${y0}px; width: ${edge(all.left, at.x + at.w) - x0}px; height: ${edge(all.top, at.y + at.h) - y0}px`;
		}
		if (names.size) this.#clear(names);
		if (inside instanceof HTMLElement) inside.style.overflow = part.width < of.width || part.height < of.height ? "clip" : "";
	}

	/**
	 * @param {Element} inside
	 * @param {Tile} tile
	 * @param {string} address
	 * @param {() => void} decoded
	 */
	#add(inside, tile, address, decoded) {
		const name = steps.name(tile);
		if (this.#all.has(name)) return;
		const img = new Image(), one = { img, tile, is_decoded: false };
		img.alt = "";
		img.src = address;
		this.#all.set(name, one);
		const finer = [...this.#all.values()].filter((other) => other.tile.step < tile.step).map((other) => other.img);
		inside.insertBefore(img, [...inside.children].find((child) => finer.some((other) => other === child)) ?? null);
		const then = () => {
			one.is_decoded = true;
			decoded();
		};
		img.decode().then(then, then);
	}

	/**
	 * Once all of these can be seen, the others go.
	 * @param {Set<string>} names
	 */
	#clear(names) {
		for (const name of names) if (!this.#all.get(name)?.is_decoded) return;
		for (const [name, { img }] of this.#all) {
			if (names.has(name)) continue;
			img.remove();
			this.#all.delete(name);
		}
	}

	stop() {
		clearTimeout(this.#rests);
		this.#viewer.stop();
		for (const { img } of this.#all.values()) img.remove();
		this.#all.clear();
	}
}
