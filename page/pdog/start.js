// Starts the program in a browser (lua/browser_client/program.lua) with `window`, and with what is written in JavaScript here.
import start from "../browser_client/program.js";
import { native } from "../native.js";
import { bytes_from_text, text_from_bytes } from "../web/bytes.js";
import { is_cached_only_requested } from "../web/stale_while_revalidate.js";
import drawing_documents from "./drawing_documents.js";
import font_specimen from "./font_specimen.js";
import framed_pdf from "./framed_pdf.js";
/** @import { Parts } from "../browser_client/program.js" */

const picture_of = (/** @type {string} */ svg, /** @type {number} */ w, /** @type {number} */ h) => ({ address: URL.createObjectURL(new Blob([svg], { type: "image/svg+xml" })), w, h });

/** For browser_client/presentation.lua. */
const bridge = {
	native, picture_of,
	addressed: (/** @type {unknown} */ pictures) => pictures,
	document_in: (/** @type {any} */ view, /** @type {string} */ name) => view.documents?.(name),
	difference: (/** @type {import("../ui/text_field.js").Field} */ field) => field.difference(),
	read_only: (/** @type {any} */ { key, style_rule, letters, field }) => ({ discriminator: "text", key, style_rule, letters, text: field.text(), coloring: field.coloring }),
	is_text: (/** @type {EventTarget | undefined} */ node) => node instanceof HTMLInputElement || node instanceof HTMLTextAreaElement,
	is_read_only: (/** @type {EventTarget | undefined} */ node) => (node instanceof HTMLInputElement || node instanceof HTMLTextAreaElement) && node.readOnly,
	show_line(/** @type {HTMLTextAreaElement} */ node, /** @type {number} */ line) {
		const lines = node.value.split("\n"), from = lines.slice(0, line - 1).reduce((sum, one) => sum + one.length + 1, 0);
		node.focus();
		node.setSelectionRange(from, from + (lines[line - 1]?.length ?? 0));
		// Browsers don't agree on whether selecting scrolls. Without long lines this is the place.
		node.scrollTop = (line - 0.5) / lines.length * node.scrollHeight - node.clientHeight / 2;
	},
};

/** @type {any} Where what is here has other fields than what Lua has under that name: pictures have an address instead of pixels, and a text field has its text as a string. */
const parts = {
	bytes: { bytes_of: bytes_from_text, text_of: text_from_bytes }, is_old_wanted: is_cached_only_requested, bridge, picture_of,
	// Texts are as large as the fonts of the settings make them; the browser has the rest.
	person_of: (/** @type {() => import("./theme.js").Theme} */ seen) => ({ rtl: false, has_weights: true, style: (/** @type {number} */ size) => ({ size: size * (seen().font?.size ?? 1) }) }),
	colorer: (/** @type {import("../browser_client/program.js").Color} */ color) => ({ open: (/** @type {string} */ language, /** @type {unknown} */ _, /** @type {string | undefined} */ around) => ({ ask: (/** @type {string} */ text, /** @type {any} */ told) => color({ language, host_language: around, text }, told) }) }),
	help_with: (/** @type {import("../ui/text_field.js").Field} */ field, /** @type {any} */ helping) => field.help_with(helping),
	canvas_shown: (/** @type {() => unknown} */ is, /** @type {(w: number, h: number) => void} */ wants, /** @type {(node: HTMLCanvasElement) => void} */ put) => ({ is, put, wants }),
	put_there: (/** @type {(node: HTMLElement) => void} */ put) => ({ is: () => ({ role: "document" }), put, wants() {} }),
	picture_at: (/** @type {string} */ address, /** @type {number} */ w, /** @type {number} */ h) => ({ address, w, h }),
	image_of(/** @type {string} */ address, /** @type {(image: { address: string, w: number, h: number } | undefined) => void} */ told) {
		// The page's rules don't let it show a data: URL.
		const [, type, content] = /^data:(image\/[^,;]+)[^,]*;base64,(.*)$/s.exec(address) ?? [];
		if (type === undefined || content === undefined) return told(undefined);
		/** @type {string} */
		let own;
		try {
			own = URL.createObjectURL(new Blob([Uint8Array.from(atob(content), (one) => one.charCodeAt(0))], { type }));
		} catch {
			return told(undefined);
		}
		const image = new Image();
		image.src = own;
		image.decode().then(() => told({ address: own, w: image.naturalWidth || 300, h: image.naturalHeight || 150 }), () => {
			URL.revokeObjectURL(own);
			told(undefined);
		}).catch(reportError);
	},
	let_go: (/** @type {{ address: string }} */ { address }) => URL.revokeObjectURL(address),
	drawing_documents,
	font_specimen,
	framed_pdf,
};
start(/** @type {any} */ (window), /** @type {Parts} */ (parts));
