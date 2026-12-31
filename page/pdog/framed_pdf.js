// Shows a PDF file in a frame, with the browser's PDF viewer, for lua/browser_client/pdf.lua. The export is undefined if the browser has no
// viewer.
/** @import { Surface } from "../browser_client/canvas_document.js" */
/** @import { Framed } from "../browser_client/pdf.js" */

/** @param {() => string} address @returns {Framed} */
function framed(address) {
	const frame = document.createElement("iframe");
	Object.assign(frame.style, { display: "block", width: "100%", height: "100%", border: "0" });
	frame.title = "PDF";
	frame.src = address();
	/** @type {Surface} */
	const surface = {
		is: () => ({ role: "document" }),
		// Uses a shadow root, which page updates don't change. A frame that is removed and inserted again loads again, so leave it in
		// place.
		put(node) {
			const root = node.shadowRoot ?? node.attachShadow({ mode: "open" });
			if (frame.parentNode !== root) root.replaceChildren(frame);
		},
		wants() {},
	};
	return {
		/** @type {any} In a page, a document is a Surface. */
		shown: surface,
		// Setting src would add an entry to the browser's history. The server requires revalidation, so an unchanged file isn't sent again.
		reload: () => frame.contentWindow?.location.replace(new URL(address(), document.baseURI)),
	};
}

export default navigator.pdfViewerEnabled ? framed : undefined;
