// What a page is seen through and scrolled in: the browser's window, or an element that has several of them beside each other
// (page/everything/presentation.js).
//
// What the page is about stays where it is on the screen when the top gets higher or lower, so that nobody presses something else than
// what was there; as lua/ui/tree.lua does it in a window. A message that comes lies over what was below the top, and whoever scrolls up
// sees that again.
//
// The page is scrolled for that. Where it can't be scrolled that far, its main part gets room before or after it, until somebody has scrolled
// past that.

// How long nobody scrolls before the room above goes, as the page is scrolled for that (ms).
const RESTS = 150;

/**
 * @param {HTMLElement} main
 * @param {number} before
 * @param {number} after
 */
function set_room(main, before, after) {
	main.style.marginBlock = before || after ? `${before}px ${after}px` : "";
}

export class Port {
	#root;
	// Logical pixels.
	#over = 0;
	#under = 0;
	#width;
	/** @type {ReturnType<typeof setTimeout> | undefined} */
	#timer;

	/**
	 * @param {HTMLElement} root what the page is in
	 * @param {AbortSignal | undefined} signal
	 */
	constructor(root, signal) {
		this.#root = root;
		this.#width = root.clientWidth;
		new ResizeObserver(() => {
			const { clientWidth } = root;
			if (!clientWidth || clientWidth === this.#width) return;
			this.#width = clientWidth;
			// Another height is also what phones say while somebody scrolls.
			if (this.#over || this.#under) this.#put(Math.min(0, this.#over - this.y), 0);
		}).observe(root);
		document.addEventListener("scroll", ({ target }) => {
			if (target !== document && target !== root) return;
			if (this.#under && !this.#over) this.#put(-this.y, this.#under);
			clearTimeout(this.#timer);
			if (this.#over) this.#timer = setTimeout(() => this.#over && this.y > 0 && this.#put(this.#over - this.y, this.#under), RESTS);
		}, { capture: true, passive: true, signal });
	}

	/** What is scrolled. Whether that is the root is up to the style sheet, which can say otherwise later. @returns {HTMLElement} */
	get node() {
		const { overflowY } = getComputedStyle(this.#root);
		return this.#root !== document.body && overflowY !== "visible" ? this.#root : document.documentElement;
	}
	/** Its edges in the browser's window. */
	get top() {
		const { node } = this;
		return node === this.#root ? node.getBoundingClientRect().top + node.clientTop : 0;
	}
	get bottom() {
		return this.top + this.node.clientHeight;
	}
	get y() {
		return this.node.scrollTop;
	}
	/** @param {number} y */
	to(y) {
		this.node.scrollTo({ top: y, behavior: "instant" });
	}
	/** @param {number} by */
	by(by) {
		this.node.scrollBy({ top: by, behavior: "instant" });
	}

	/** Where what is under its header begins. */
	get below_header() {
		return this.top + this.#header_height();
	}
	#header_height() {
		return this.#root.querySelector(":scope > header")?.getBoundingClientRect().height ?? 0;
	}

	/** @returns {HTMLElement | null} */
	get #main() {
		return this.#root.querySelector(":scope > :is(main, section)");
	}

	/**
	 * The page's, without the room.
	 * @param {HTMLElement} main
	 */
	#height_of(main) {
		const { paddingBottom, borderBottomWidth } = getComputedStyle(this.#root);
		return main.getBoundingClientRect().bottom - this.top + this.y - this.#over + parseFloat(paddingBottom) + parseFloat(borderBottomWidth);
	}

	/**
	 * Has main begin so far below its place under the top; less than 0: that much of it is scrolled away.
	 * @param {number} offset
	 * @param {number} most how much room there may be after it
	 */
	#put(offset, most) {
		const main = this.#main, root = this.#root;
		if (!main) return;
		const y = Math.max(0, -offset), end = this.#height_of(main);
		this.#over = Math.max(0, offset);
		this.#under = y > 0 ? Math.min(most, Math.max(0, y + this.node.clientHeight - end)) : 0;
		set_room(main, this.#over, this.#under);
		// Or the room after main would be outside of the root, and the header, which stays in that, would be scrolled away.
		root.style.display = this.#under && getComputedStyle(root).display === "block" ? "flow-root" : this.#under ? root.style.display : "";
		if (Math.abs(y - this.y) >= 0.5) this.to(y);
	}

	/**
	 * Browsers take what is behind the top for seen.
	 * @param {Element} node a field that somebody types in
	 */
	uncover(node) {
		const hidden = this.below_header - node.getBoundingClientRect().top;
		if (hidden >= 1 && this.#main?.contains(node) && node.localName !== "textarea") this.by(-hidden);
	}

	/**
	 * To be called before something changes; what it gives back, after that. A browser scrolls a page that gets shorter, and wouldn't say
	 * then where it was; so there is enough room meanwhile, if the top gets lower.
	 * @param {boolean} is_other something else will be shown, which has no place to keep
	 * @returns {() => void}
	 */
	hold_still(is_other) {
		const main = this.#main, height = this.#header_height();
		// What fills the page (lua/ui/styles.lua) scrolls by itself.
		if (!main || main.querySelector(":scope > :is(textarea, figure, iframe, canvas)")) return () => {};
		if (is_other) return () => this.#put(Math.min(0, this.#over - this.y), 0);
		set_room(main, this.#over, this.#under + height);
		return () => {
			const by = this.#header_height() - height;
			// As far as it could be scrolled if the top was as before.
			const y = Math.min(this.y, Math.max(0, this.#height_of(main) - by + this.#over + this.#under - this.node.clientHeight));
			if (Math.abs(by) >= 0.01) this.#put(this.#over - y - by, Infinity);
			else set_room(main, this.#over, this.#under);
		};
	}
}
