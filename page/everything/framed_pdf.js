// Shows a PDF file with the browser's own viewer, in a frame, for lua/in_page/pdf.lua.
//
//   framed_pdf(address) -> a Framed; undefined if this browser has no viewer
/** @import { Surface } from "../drawn.js" */
/** @import { Framed } from "../in_page/pdf.js" */

/** @param {() => string} address @returns {Framed} */
function framed(address) {
	const frame = document.createElement("iframe");
	Object.assign(frame.style, { display: "block", width: "100%", height: "100%", border: "0" });
	frame.title = "PDF";
	frame.src = address();
	/** @type {Surface} */
	const surface = {
		is: () => ({ role: "document" }),
		// In a tree of its own, as page/show.js makes the other frames as high as what is in them. Taken out and put in again, a frame begins anew, so it stays where it is.
		put(node) {
			const root = node.shadowRoot ?? node.attachShadow({ mode: "open" });
			if (frame.parentNode !== root) root.replaceChildren(frame);
		},
		wants() {},
	};
	return {
		/** @type {any} In a page, a document is a Surface. */
		shown: surface,
		// A new src would be a step in the browser's history. The browser asks whether the file is still the same, and only then loads it again.
		reload: () => frame.contentWindow?.location.replace(new URL(address(), document.baseURI)),
	};
}

export default navigator.pdfViewerEnabled ? framed : undefined;
