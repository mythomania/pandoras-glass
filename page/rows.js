// The lines of a table, in groups (`tbody`). Those near what is seen have their lines. The others are as high as theirs
// would be, and hold only their names, which the browser's own search finds. So 100,000 songs are 1,000 groups and some hundred
// lines, and the page scrolls with the browser's bar.
import * as changes from "./things/changes.js";
import { match, match_all } from "./match.js";
/** @import { Element as Wanted } from "./ui/markup.js" */
/** @import { Table } from "./ui/things.js" */

// About as many lines in a group.
const SIZE = 100;
// How long names are put into groups before the browser gets its turn.
const SLICE_MS = 4;

/** @type {(work: () => void) => void} */
const when_idle = typeof requestIdleCallback === "function" ? requestIdleCallback : (work) => setTimeout(work, 50);

/**
 * index: of the line in the table, from 1.
 * @typedef {{ id: string, index: number, made: Table["row"], look: Table["row_look"], reader: changes.Reader, wanted: Wanted }} Line
 * top: of the line below the header, in pixels. first: index of the first line that is whole on the screen.
 * @typedef {{ id: string, index: number, top: number, first: number }} Place
 * height: undefined as long as nobody has seen it.
 * @typedef {{ node: HTMLElement, lines: Line[] | undefined, is_near: boolean, names: string, height: number | undefined }} Group
 */

export class Rows {
	/** @type {Group[]} */
	#groups = [];
	/** @type {WeakMap<Element, Group>} */
	#group_of = new WeakMap();
	/** @type {Map<string, Line>} */
	#lines = new Map();
	#size = SIZE;
	#across = 1;
	#width = 0;
	// The group whose names come next; undefined if all have theirs.
	/** @type {number | undefined} */
	#unnamed;
	/** @type {Element | undefined} */
	#marked;
	#table;
	#el;
	#make;
	#soon;
	#sight;

	/**
	 * @param {HTMLElement} table
	 * @param {Table} el
	 * @param {(id: string, index: number) => Wanted} make the elements of a line
	 * @param {() => void} soon has update() called, as something in a line is different
	 */
	constructor(table, el, make, soon) {
		this.#table = table;
		this.#el = el;
		this.#make = make;
		this.#soon = soon;
		// Two screens before and after.
		this.#sight = new IntersectionObserver((entries) => {
			for (const { target, isIntersecting } of entries) {
				const group = this.#group_of.get(target);
				if (group) group.is_near = isIntersecting;
			}
			this.#fill();
		}, { rootMargin: "200% 0px" });
		for (const node of table.querySelectorAll("tbody")) this.#add(node);
		new ResizeObserver(() => {
			if (table.clientWidth === this.#width) return;
			this.#width = table.clientWidth;
			this.forget_heights();
			this.update(this.#el);
		}).observe(table);
	}

	get table() {
		return this.#table;
	}

	/** How many are side by side. */
	get across() {
		return this.#across;
	}

	/** How many are in sight, without the last. */
	seen() {
		const top = header_height();
		let count = 0;
		for (const { node, lines } of this.#groups) {
			if (!lines || node.getBoundingClientRect().bottom <= top) continue;
			for (const line of node.children) {
				const box = line.getBoundingClientRect();
				// Browsers put what is scrolled on whole pixels.
				if (box.bottom > top + 1 && box.top < innerHeight - 1) count++;
			}
		}
		return Math.max(1, count - 1);
	}

	/** @param {string} id */
	node(id) {
		const line = this.#lines.get(id);
		const at = line ? (line.index - 1) % this.#size : 0;
		return line && this.#groups[Math.floor((line.index - 1) / this.#size)]?.node.children[at];
	}

	/** The lines look different, so the groups that have none now would be of another height. */
	forget_heights() {
		for (const group of this.#groups) group.height = undefined;
	}

	/**
	 * Something in the lines that are there may be different.
	 * @param {string | undefined} active the line that holds its place if one of them grows
	 */
	refresh(active) {
		if (![...this.#lines.values()].some(({ reader }) => reader.changed)) return;
		const place = this.place(active);
		// Otherwise the browser holds on to something, too.
		document.documentElement.style.overflowAnchor = "none";
		this.#groups.forEach((group, at) => {
			if (group.lines) this.#show(group, at);
		});
		this.go(place);
		document.documentElement.style.overflowAnchor = "";
	}

	/**
	 * The table is another one, or what it shows.
	 * @param {Table} el
	 */
	update(el) {
		this.#el = el;
		const first = this.#groups[0]?.node ?? this.#add(this.#table.appendChild(document.createElement("tbody")));
		const style = getComputedStyle(first);
		this.#across = Math.max(1, style.gridTemplateColumns.split(" ").length);
		// Whole lines of tiles in each group.
		this.#size = this.#across * Math.max(1, Math.round(SIZE / this.#across));
		const count = Math.max(1, Math.ceil(el.source.count() / this.#size));
		while (this.#groups.length < count) this.#add(this.#table.appendChild(document.createElement("tbody")));
		for (const group of this.#groups.splice(count)) {
			this.#sight.unobserve(group.node);
			this.#forget(group);
			group.node.remove();
		}
		const gap = style.rowGap === "normal" ? "" : style.rowGap;
		for (const group of this.#groups) group.node.style.marginBlockStart = group === this.#groups[0] ? "" : gap;
		// Before anybody has looked, the beginning is what is seen.
		if (this.#lines.size === 0 && this.#groups[0]) this.#groups[0].is_near = true;
		this.#fill();
	}

	/**
	 * What holds its place when lines change: that line if it is seen, or else the first that starts on the screen.
	 * @param {string | undefined} active
	 * @returns {Place | undefined}
	 */
	place(active) {
		const top = header_height();
		/**
		 * @param {string} id
		 * @param {number} [first]
		 * @returns {Place | undefined}
		 */
		const place_of = (id, first) => {
			const node = this.node(id), line = this.#lines.get(id);
			const box = node?.getBoundingClientRect();
			if (!line || !box || box.top <= top - 1 || box.bottom >= innerHeight + 1) return undefined;
			return { id, index: line.index, top: box.top - top, first: first ?? line.index };
		};
		/** @returns {Place | undefined} */
		const first = () => {
			for (const { node, lines } of this.#groups) {
				if (!lines || node.getBoundingClientRect().bottom < top) continue;
				for (const { id } of lines) {
					const place = place_of(id);
					if (place) return place;
				}
			}
			return undefined;
		};
		const place = first();
		return (active === undefined ? undefined : place_of(active, place?.index)) ?? place;
	}

	/**
	 * Puts that line where it was on the screen, or the one that took its place in the list.
	 * @param {Place | undefined} place
	 */
	go(place) {
		if (!place) return;
		const { source } = this.#el;
		const index = Math.max(1, Math.min(source.index_of(place.id)[0], source.count()));
		const id = source.key_at(index);
		const group = this.#groups[Math.floor((index - 1) / this.#size)];
		if (id === undefined || !group) return;
		if (!group.lines) {
			group.is_near = true;
			this.#fill();
		}
		const node = this.node(id);
		const by = node ? node.getBoundingClientRect().top - header_height() - place.top : 0;
		// Parts of pixels would add up.
		if (Math.abs(by) >= 1) scrollBy(0, by);
	}

	/**
	 * Has that line in sight, and gives it: at the nearer edge, or at the lower one if it was further down before.
	 * @param {string} id
	 * @param {number | undefined} first index of the first line that was on the screen before a change
	 */
	reveal(id, first) {
		const [index, is_there] = this.#el.source.index_of(id);
		const group = this.#groups[Math.floor((index - 1) / this.#size)];
		if (!is_there || !group) return undefined;
		if (!group.is_near) {
			group.is_near = true;
			this.#fill();
		}
		const node = this.node(id);
		this.mark(node);
		const box = node?.getBoundingClientRect();
		node?.scrollIntoView({ block: box && first && index > first && box.bottom <= header_height() ? "end" : "nearest" });
		return node;
	}

	/**
	 * Tab gets to that line, or to the whole table if it isn't there. A browser that brings it into view leaves room for the
	 * header.
	 * @param {Element | undefined} node
	 */
	mark(node) {
		if (this.#marked !== node && this.#marked instanceof HTMLElement) {
			this.#marked.tabIndex = -1;
			this.#marked.style.scrollMarginBlockStart = "";
		}
		if (node instanceof HTMLElement) {
			node.tabIndex = 0;
			node.style.scrollMarginBlockStart = `${header_height()}px`;
		}
		this.#table.tabIndex = node ? -1 : 0;
		this.#marked = node;
	}

	/** @param {HTMLElement} node */
	#add(node) {
		const group = { node, lines: undefined, is_near: false, names: "", height: undefined };
		this.#groups.push(group);
		this.#group_of.set(node, group);
		this.#sight.observe(node);
		return node;
	}

	/** @param {Group} group */
	#forget(group) {
		for (const line of group.lines ?? []) {
			// It may stand in another group by now.
			if (this.#lines.get(line.id) !== line) continue;
			changes.forget(line.reader);
			this.#lines.delete(line.id);
		}
		group.lines = undefined;
	}

	#fill() {
		this.#groups.forEach((group, at) => {
			if (group.is_near) this.#show(group, at);
		});
		let height = 0, measured = 0;
		for (const { node, lines } of this.#groups) {
			if (!lines?.length) continue;
			height += node.offsetHeight;
			measured += lines.length;
		}
		this.#groups.forEach((group, at) => {
			const count = Math.min(this.#size, this.#el.source.count() - at * this.#size);
			if (!group.is_near) this.#empty(group, measured && (count * height) / measured);
		});
		this.#name();
	}

	/**
	 * @param {Group} group
	 * @param {number} at which group it is, from 0
	 */
	#show(group, at) {
		const { node } = group;
		const from = at * this.#size + 1;
		const to = Math.min(from + this.#size - 1, this.#el.source.count());
		if (!group.lines) {
			if (group.names) node.textContent = group.names = "";
			node.hidden = false;
			node.style.blockSize = node.style.lineHeight = node.style.whiteSpace = "";
		}
		const { row, row_look, source } = this.#el;
		/** @type {Line[]} */
		const lines = [];
		for (let index = from; index <= to; index++) {
			const id = source.key_at(index);
			if (id === undefined) continue;
			let line = this.#lines.get(id);
			if (!line || line.reader.changed || line.index !== index || line.made !== row || line.look !== row_look) {
				const reader = line?.reader ?? changes.reader(this.#soon);
				const [wanted, why] = changes.reading(reader, () => this.#make(id, index));
				if (!wanted) throw new Error(why);
				line = { id, index, made: row, look: row_look, reader, wanted };
				this.#lines.set(id, line);
			}
			lines.push(line);
		}
		const before = group.lines;
		group.lines = lines;
		if (before?.length === lines.length && lines.every((line, at) => line.id === before[at]?.id)) {
			lines.forEach((line, at) => {
				const one = node.children[at];
				if (one && line !== before[at]) match(one, line.wanted);
			});
			return;
		}
		match_all(node, lines.map((line) => line.wanted));
		for (const line of before ?? []) {
			if (this.#lines.get(line.id) !== line || lines.includes(line)) continue;
			const [index, is_there] = source.index_of(line.id);
			if (is_there && index === line.index) continue;
			changes.forget(line.reader);
			this.#lines.delete(line.id);
		}
	}

	/**
	 * @param {Group} group
	 * @param {number} height what it is guessed to be
	 */
	#empty(group, height) {
		const { node } = group;
		if (group.lines) {
			group.height = node.offsetHeight;
			this.#forget(group);
			node.replaceChildren();
		}
		const size = `${group.height ?? height}px`;
		if (node.style.blockSize === size) return;
		node.style.blockSize = size;
		// Each name stands where its line would be, for a browser that scrolls to one that it has found.
		node.style.lineHeight = `${(group.height ?? height) / this.#size}px`;
		node.style.whiteSpace = "pre";
	}

	/** Puts their names into the groups that have no lines, a few at a time. */
	#name() {
		const is_going_on = this.#unnamed !== undefined;
		this.#unnamed = 0;
		if (is_going_on) return;
		const go_on = () => {
			const end = performance.now() + SLICE_MS;
			const { source } = this.#el;
			let at = this.#unnamed ?? 0;
			for (; at < this.#groups.length && performance.now() < end; at++) {
				const group = this.#groups[at];
				if (!group || group.lines) continue;
				const names = [];
				for (let index = at * this.#size + 1; index <= (at + 1) * this.#size; index++) {
					const id = source.key_at(index);
					if (id !== undefined) names.push(source.name(id));
				}
				const text = names.join("\n");
				if (group.names !== text) group.node.textContent = group.names = text;
				group.node.setAttribute("hidden", "until-found");
			}
			this.#unnamed = at < this.#groups.length ? at : undefined;
			if (this.#unnamed !== undefined) when_idle(go_on);
		};
		when_idle(go_on);
	}
}

function header_height() {
	return document.querySelector("header")?.getBoundingClientRect().height ?? 0;
}
