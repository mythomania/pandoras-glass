// Shows a PDF file with the browser's own viewer, in a frame, for lua/in_page/pdf.lua.
//
//   framed_pdf(at, trouble) -> a Framed; undefined if this browser has no viewer
import { address_there } from "../web/asking.js";
/** @import { Surface } from "../drawn.js" */
/** @import { Framed } from "../in_page/pdf.js" */

/** @param {() => string} at @param {(why: string) => void} trouble @returns {Framed} */
function framed(at, trouble) {
	const frame = document.createElement("iframe");
	Object.assign(frame.style, { display: "block", width: "100%", height: "100%", border: "0" });
	frame.title = "PDF";
	let is_closed = false, asks = false, address = "", number = 0;
	const stop = new AbortController();
	/** @param {(why: string | undefined) => void} told */
	async function read(told) {
		const own = ++number;
		try {
			const answer = await fetch(new URL(address_there(at(), "read"), document.baseURI), { signal: stop.signal });
			if (!answer.ok) throw new Error("Can't read the file.");
			const content = new Blob([await answer.blob()], { type: "application/pdf" });
			if (is_closed || own !== number) return;
			const before = address;
			address = URL.createObjectURL(content);
			frame.src = address;
			if (before) URL.revokeObjectURL(before);
			told(undefined);
		} catch (error) {
			if (!is_closed) told(error instanceof Error ? error.message : String(error));
		}
	}
	/** @type {Surface} */
	const surface = {
		is: () => ({ role: "document", asks, focused: () => void (asks = false) }),
		// In a tree of its own, as page/show.js makes the other frames as high as what is in them. Taken out and put in again, a frame begins anew, so it stays where it is.
		put(node) {
			const root = node.shadowRoot ?? node.attachShadow({ mode: "open" });
			if (frame.parentNode !== root) root.replaceChildren(frame);
		},
		wants() {},
	};
	void read((why) => { if (why) trouble(why); });
	return {
		/** @type {any} In a page, a document is a Surface. */
		shown: surface,
		reload: (told) => void read(told),
		close() {
			is_closed = true;
			stop.abort();
			if (address) URL.revokeObjectURL(address);
		},
	};
}

export default navigator.pdfViewerEnabled ? framed : undefined;
