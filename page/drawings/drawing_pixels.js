// The font of the text in drawings. Replaces lua/drawings/drawing_pixels.lua in a page, which only the computer needs to make pixels.

/** Returns the font of the interface. */
export function get_font_family() {
	return getComputedStyle(document.querySelector(".desk > article") ?? document.body).fontFamily;
}
