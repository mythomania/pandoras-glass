// What the page is about stays where it is on the screen when the top gets higher or lower, so that nobody presses something else than
// what was there; as lua/ui/tree.lua does it in a window. A message that comes lies over what was below the top, and whoever scrolls up
// sees that again.
//
// The page is scrolled for that. Where it can't be scrolled that far, main gets room before or after it, until somebody has scrolled
// past that.

// Logical pixels.
let over = 0, under = 0;

export function header_height() {
	return document.querySelector("header")?.getBoundingClientRect().height ?? 0;
}

/**
 * @param {HTMLElement} main
 * @param {number} before
 * @param {number} after
 */
function set_room(main, before, after) {
	main.style.marginBlock = before || after ? `${before}px ${after}px` : "";
}

/**
 * The page's, without the room.
 * @param {HTMLElement} main
 */
function height_of(main) {
	const { paddingBottom, borderBottomWidth } = getComputedStyle(document.body);
	return main.getBoundingClientRect().bottom + scrollY - over + parseFloat(paddingBottom) + parseFloat(borderBottomWidth);
}

/**
 * Has main begin so far below its place under the top; less than 0: that much of it is scrolled away.
 * @param {number} offset
 * @param {number} most how much room there may be after it
 */
function put(offset, most) {
	const main = document.querySelector("main"), { body } = document;
	if (!main) return;
	const y = Math.max(0, -offset), end = height_of(main);
	over = Math.max(0, offset);
	under = y > 0 ? Math.min(most, Math.max(0, y + document.documentElement.clientHeight - end)) : 0;
	set_room(main, over, under);
	// Or the room after main would be outside of body, and the header, which stays in body, would be scrolled away.
	body.style.display = under && getComputedStyle(body).display === "block" ? "flow-root" : under ? body.style.display : "";
	if (Math.abs(y - scrollY) >= 0.5) scrollTo(0, y);
}

/**
 * Browsers take what is behind the top for seen.
 * @param {Element} node a field that somebody types in
 */
export function uncover(node) {
	const hidden = header_height() - node.getBoundingClientRect().top;
	if (hidden >= 1 && node.closest("main") && node.localName !== "textarea") scrollBy(0, -hidden);
}

/**
 * To be called before something changes; what it gives back, after that. A browser scrolls a page that gets shorter, and wouldn't say
 * then where it was; so there is enough room meanwhile, if the top gets lower.
 * @param {boolean} is_other something else will be shown, which has no place to keep
 * @returns {() => void}
 */
export function hold_still(is_other) {
	const main = document.querySelector("main"), height = header_height();
	// One field that fills the page scrolls by itself.
	if (!main || main.querySelector(":scope > textarea")) return () => {};
	if (is_other) return () => put(Math.min(0, over - scrollY), 0);
	set_room(main, over, under + height);
	return () => {
		const by = header_height() - height;
		// As far as it could be scrolled if the top was as before.
		const y = Math.min(scrollY, Math.max(0, height_of(main) - by + over + under - document.documentElement.clientHeight));
		if (Math.abs(by) >= 0.01) put(over - y - by, Infinity);
		else set_room(main, over, under);
	};
}

let width = innerWidth;
addEventListener("resize", () => {
	// Another height is also what phones say while somebody scrolls.
	if (innerWidth !== width && (over || under)) put(Math.min(0, over - scrollY), 0);
	width = innerWidth;
});
// How long nobody scrolls before the room above goes, as the page is scrolled for that (ms).
const RESTS = 150;
/** @type {ReturnType<typeof setTimeout> | undefined} */
let timer;
document.addEventListener("scroll", () => {
	if (under && !over) put(-scrollY, under);
	clearTimeout(timer);
	if (over) timer = setTimeout(() => over && scrollY > 0 && put(over - scrollY, under), RESTS);
}, { passive: true });
