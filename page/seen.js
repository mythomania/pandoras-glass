// Whether the browser shows the place where the page is scrolled to.
//
// Firefox 160 can go on showing the old place when a page gets shorter and is scrolled at the same time, on a machine that has much to
// do: scrollY is 0, and what is seen is the end, without the header. Presses reach nothing then, until somebody scrolls. It says so
// itself, as visualViewport is somewhere else than the page, though nothing is enlarged.

// How long after a change it is looked for (ms).
const FOR = 2000;

let until = 0;

/** Not while a phone's keyboard or an enlarged page makes what is seen smaller, as it can be elsewhere then. */
function is_elsewhere() {
	const seen = visualViewport;
	return seen !== null && seen.scale === 1 && Math.abs(seen.height - document.documentElement.clientHeight) < 1 && seen.offsetTop >= 1;
}

function look() {
	if (performance.now() > until || !is_elsewhere()) return;
	const y = scrollY;
	// It only does something about it if the page is scrolled to another place.
	scrollTo(0, y > 0 ? y - 1 : 1);
	scrollTo(0, y);
}

/** To be called when the page may have become shorter. */
export function look_after_place() {
	if (!until) visualViewport?.addEventListener("scroll", look);
	until = performance.now() + FOR;
	setTimeout(look, 100);
}
