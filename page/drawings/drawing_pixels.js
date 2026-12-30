// The letters of what is drawn over something in a page. Pixels of it are only made on the computer (lua/drawings/drawing_pixels.lua).

/** The font that they have, which is that of the interface. */
export function family() {
	return getComputedStyle(document.querySelector(".desk > article") ?? document.body).fontFamily;
}
