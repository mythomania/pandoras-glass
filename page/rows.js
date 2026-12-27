// The lines of a table, in groups (`tbody`). Those near what is seen get their lines at once, the others while the browser has nothing
// else to do, so that all of the table is there to find, print and read aloud. `content-visibility` has the browser lay out only the groups
// that are near. Beyond MOST_LINES the others hold only their names, which the browser's own search finds. So 100,000 songs are 1,000
// groups and some hundred lines. A line that isn't here yet (ui/control.js, Source) is asked for by the group that it's in, which shows
// its lines once it has all of them.
import * as changes from "./things/changes.js";
import { match, match_all } from "./match.js";
/** @import { Element as Wanted } from "./ui/markup.js" */
/** @import { Table } from "./ui/things.js" */
/** @import { Port } from "./port.js" */

// About as many lines in a group.
const SIZE = 100;
// Larger tables don't have all of their lines in the page. 30,000 files take 0.5 s to make and 130 MB more than those near what is seen.
const MOST_LINES = 30000;
// How long groups that nobody sees are filled before the browser gets its turn.
const SLICE_MS = 4;

/** @type {(work: () => void) => void} */
const when_idle = typeof requestIdleCallback === "function" ? requestIdleCallback : (work) => setTimeout(work, 50);

/**
 * index: of the line in the table, from 1. is_unseen: made without what costs something to get (ui/things.js, Table).
 * @typedef {{ id: string, index: number, is_unseen: boolean, made: Table["row"], look: Table["row_look"], reader: changes.Reader, wanted: Wanted }} Line
 * top: of the line below the header, in pixels. first: index of the first line that is whole on the screen.
 * @typedef {{ id: string, index: number, top: number, first: number }} Place
 * height: when it was near the last time; undefined if it never was. stands: the size that the browser has instead of laying it out, "" for none. reader: of which lines are in it.
 * @typedef {{ node: HTMLElement, lines: Line[] | undefined, is_near: boolean, names: string, height: number | undefined, stands: string | undefined, reader: changes.Reader }} Group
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
	// Pixels for each line, as measured last. Until then a guess, as groups without any height would all be in sight, and all be asked for.
	#each = 30;
	#width = 0;
	// The next of those that aren't near to be brought up to date; undefined if all are.
	/** @type {number | undefined} */
	#later;
	/** @type {Element | undefined} */
	#marked;
	// Where to go, while it isn't known yet where that is, or its lines aren't here.
	/** @type {Place | undefined} */
	#held;
	// The line that it stood at last.
	/** @type {string | undefined} */
	#stood;
	#going;
	#table;
	#el;
	#make;
	#soon;
	#sight;
	#port;

	/**
	 * @param {HTMLElement} table
	 * @param {Port} port
	 * @param {Table} el
	 * @param {(id: string, index: number, is_unseen: boolean) => Wanted} make the elements of a line
	 * @param {() => void} soon has update() called, as something in a line is different
	 */
	constructor(table, port, el, make, soon) {
		this.#port = port;
		this.#table = table;
		this.#el = el;
		this.#make = make;
		this.#soon = soon;
		this.#going = changes.reader(soon);
		// Two screens before and after.
		this.#sight = new IntersectionObserver((entries) => {
			for (const { target, isIntersecting, boundingClientRect } of entries) {
				const group = this.#group_of.get(target);
				if (!group) continue;
				if (group.is_near && !isIntersecting && group.lines) group.height = boundingClientRect.height;
				group.is_near = isIntersecting;
			}
			this.#fill();
			// The active one may have come with them.
			soon();
		}, { rootMargin: "200% 0px", scrollMargin: "200% 0px" });
		for (const node of table.querySelectorAll("tbody")) this.#add(node);
		// Whoever scrolls by hand doesn't want to go anywhere else any more.
		for (const type of ["wheel", "touchmove"]) table.addEventListener(type, () => this.#held = this.#stood = undefined, { passive: true });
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
		const top = this.#port.below_header, { bottom } = this.#port;
		let count = 0;
		for (const { node, lines, is_near } of this.#groups) {
			if (!lines || !is_near || node.getBoundingClientRect().bottom <= top) continue;
			for (const line of node.children) {
				const box = line.getBoundingClientRect();
				// Browsers put what is scrolled on whole pixels.
				if (box.bottom > top + 1 && box.top < bottom - 1) count++;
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
		if (!this.#going.changed && !this.#groups.some(({ is_near, reader }) => is_near && reader.changed)
			&& ![...this.#lines.values()].some(({ reader }) => reader.changed)) return;
		const place = this.#held ?? this.place(active);
		// Otherwise the browser holds on to something, too.
		this.#port.node.style.overflowAnchor = "none";
		this.#show_near();
		this.#measure();
		this.go(place);
		this.#port.node.style.overflowAnchor = "";
		this.#fill_later();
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
			changes.forget(group.reader);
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
		if (this.#held) return this.#held;
		const top = this.#port.below_header, { bottom } = this.#port;
		/**
		 * @param {string} id
		 * @param {number} [first]
		 * @returns {Place | undefined}
		 */
		const place_of = (id, first) => {
			const line = this.#lines.get(id);
			// The browser hasn't laid out the others.
			const node = line && this.#groups[Math.floor((line.index - 1) / this.#size)]?.is_near ? this.node(id) : undefined;
			const box = node?.getBoundingClientRect();
			if (!line || !box || box.top <= top - 1 || box.bottom >= bottom + 1) return undefined;
			return { id, index: line.index, top: box.top - top, first: first ?? line.index };
		};
		/** @returns {Place | undefined} */
		const first = () => {
			for (const { node, lines, is_near } of this.#groups) {
				if (!lines || !is_near || node.getBoundingClientRect().bottom < top) continue;
				for (const { id } of lines) {
					const place = place_of(id);
					if (place) return place;
				}
			}
			return undefined;
		};
		const begins = first(), stood = this.#stood === undefined ? undefined : place_of(this.#stood, begins?.index);
		// Of several side by side, the one it already held on to, so that a look that shows fewer of them stands there again.
		const place = begins && stood && Math.abs(stood.top - begins.top) < 1 ? stood : begins;
		const found = (active === undefined ? undefined : place_of(active, begins?.index)) ?? place;
		this.#stood = found?.id;
		return found;
	}

	/**
	 * Puts that line where it was on the screen, or the one that took its place in the list.
	 * @param {Place | undefined} place
	 */
	go(place) {
		this.#held = undefined;
		this.#stood = place?.id;
		changes.forget(this.#going);
		if (!place) return;
		const { source } = this.#el;
		const [index] = changes.reading(this.#going, () => {
			const [at] = source.index_of(place.id);
			return at === undefined ? 0 : Math.max(1, Math.min(at, source.count()));
		});
		// It is told when that is known.
		if (!index) return void (this.#held = place);
		const group = this.#groups[Math.floor((index - 1) / this.#size)];
		if (!group) return;
		if (!group.is_near) {
			group.is_near = true;
			this.#fill();
		}
		if (!group.lines) {
			// So that what is seen there is asked for. Its lines come to where they were as soon as they are here.
			const { top, bottom } = group.node.getBoundingClientRect();
			if (bottom < this.#port.below_header || top > this.#port.bottom) group.node.scrollIntoView();
			this.#held = place;
			return;
		}
		const id = source.key_at(index);
		const node = id === undefined ? undefined : this.node(id);
		const by = node ? node.getBoundingClientRect().top - this.#port.below_header - place.top : 0;
		// Parts of pixels would add up.
		if (Math.abs(by) >= 1) this.#port.by(by);
	}

	/**
	 * Has that line in sight, and gives it: at the nearer edge, or at the lower one if it was further down before. Gives nothing if it isn't
	 * known yet where it is, or it isn't here.
	 * @param {string} id
	 * @param {number | undefined} first index of the first line that was on the screen before a change
	 */
	reveal(id, first) {
		const [index, is_there] = this.#el.source.index_of(id);
		if (index === undefined) return undefined;
		const group = this.#groups[Math.floor((index - 1) / this.#size)];
		if (!is_there || !group) return undefined;
		this.#held = undefined;
		if (!group.is_near) {
			group.is_near = true;
			this.#fill();
		}
		if (!group.lines) {
			// Its lines come later, and are as high as here is room for them.
			const { top, bottom } = group.node.getBoundingClientRect();
			if (bottom < this.#port.below_header || top > this.#port.bottom) group.node.scrollIntoView();
			return undefined;
		}
		const node = this.node(id);
		this.mark(node);
		const box = node?.getBoundingClientRect();
		node?.scrollIntoView({ block: box && first && index > first && box.bottom <= this.#port.below_header ? "end" : "nearest" });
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
			node.style.scrollMarginBlockStart = `${this.#port.below_header - this.#port.top}px`;
		}
		this.#table.tabIndex = node ? -1 : 0;
		this.#marked = node;
	}

	/** @param {HTMLElement} node */
	#add(node) {
		const group = { node, lines: undefined, is_near: false, names: "", height: undefined, stands: undefined, reader: changes.reader(this.#soon) };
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
		this.#show_near();
		this.#measure();
		this.#fill_later();
	}

	#show_near() {
		this.#groups.forEach((group, at) => {
			if (group.is_near) this.#show(group, at);
		});
	}

	/** Whether all lines are in the page, also those that nobody sees. */
	#has_all() {
		const { source } = this.#el;
		return !source.is_far && source.count() <= MOST_LINES;
	}

	/** Groups that aren't near are as high as when they were, or as their lines would be. */
	#measure() {
		let height = 0, measured = 0;
		for (const { node, lines, is_near } of this.#groups) {
			if (!lines?.length || !is_near) continue;
			height += node.offsetHeight;
			measured += lines.length;
		}
		if (height > 0) this.#each = height / measured;
		const has_all = this.#has_all();
		this.#groups.forEach((group, at) => {
			const count = Math.max(0, Math.min(this.#size, this.#el.source.count() - at * this.#size));
			if (group.lines && (group.is_near || has_all)) this.#stand(group, count);
			else this.#empty(group, count * this.#each);
		});
	}

	/**
	 * Has the browser lay it out only while it's near.
	 * @param {Group} group
	 * @param {number} count of its lines
	 */
	#stand(group, count) {
		const size = group.is_near ? "" : `${group.height ?? count * this.#each}px`, { style } = group.node;
		// The browser writes it in a way of its own, so it's compared with what was set.
		if (group.stands === size) return;
		group.stands = size;
		style.contentVisibility = size && "auto";
		style.containIntrinsicBlockSize = size;
	}

	/**
	 * @param {Group} group
	 * @param {number} at which group it is, from 0
	 */
	#show(group, at) {
		const { node } = group;
		const from = at * this.#size + 1;
		const { row, row_look, source } = this.#el;
		const [ids, wrong] = changes.reading(group.reader, () => {
			const to = Math.min(from + this.#size - 1, source.count());
			/** @type {string[]} */
			const all = [];
			for (let index = from; index <= to; index++) {
				const id = source.key_at(index);
				if (id !== undefined) all.push(id);
			}
			return { all, is_here: all.length === Math.max(0, to - from + 1) };
		});
		if (!ids) throw new Error(wrong);
		// Until all are here, those that were there stay.
		if (!ids.is_here) return;
		if (!group.lines) {
			if (group.names) node.textContent = group.names = "";
			node.hidden = false;
			node.style.blockSize = node.style.lineHeight = node.style.whiteSpace = "";
		}
		/** @type {Line[]} */
		const lines = [];
		for (const [at, id] of ids.all.entries()) {
			const index = from + at;
			let line = this.#lines.get(id);
			if (!line || line.reader.changed || line.is_unseen && group.is_near || line.index !== index || line.made !== row || line.look !== row_look) {
				const reader = line?.reader ?? changes.reader(this.#soon);
				const is_unseen = !group.is_near;
				const [wanted, why] = changes.reading(reader, () => this.#make(id, index, is_unseen));
				if (!wanted) throw new Error(why);
				line = { id, index, is_unseen, made: row, look: row_look, reader, wanted };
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
		if (!group.is_near) changes.forget(group.reader);
		if (group.lines) {
			group.stands = undefined;
			node.style.contentVisibility = node.style.containIntrinsicBlockSize = "";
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

	/** Brings the groups that aren't near up to date, a few at a time: with their lines, or only the names of these. */
	#fill_later() {
		if (this.#el.source.is_far) return;
		const is_going_on = this.#later !== undefined;
		this.#later = 0;
		if (is_going_on) return;
		const go_on = () => {
			const end = performance.now() + SLICE_MS;
			const { source } = this.#el, has_all = this.#has_all();
			let at = this.#later ?? 0;
			for (; at < this.#groups.length && performance.now() < end; at++) {
				const group = this.#groups[at];
				if (!group || group.is_near) continue;
				if (has_all) {
					this.#stand(group, Math.min(this.#size, source.count() - at * this.#size));
					this.#show(group, at);
					continue;
				}
				if (group.lines) continue;
				const names = [];
				for (let index = at * this.#size + 1; index <= (at + 1) * this.#size; index++) {
					const id = source.key_at(index);
					if (id !== undefined) names.push(source.name(id));
				}
				const text = names.join("\n");
				if (group.names !== text) group.node.textContent = group.names = text;
				group.node.setAttribute("hidden", "until-found");
			}
			this.#later = at < this.#groups.length ? at : undefined;
			if (this.#later !== undefined) when_idle(go_on);
		};
		when_idle(go_on);
	}
}
