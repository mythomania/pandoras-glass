// Starts the program in a browser (lua/in_page/program.lua) with `window`, and with what is written in JavaScript here.
import start from "../in_page/program.js";
import { large_of, native } from "../native.js";
import { FILES, given_files, given_of } from "../window/transfer.js";
import { buffers, side } from "../web/asking.js";
import drawing_documents from "./drawing_documents.js";
import framed_pdf from "./framed_pdf.js";
import opening_pictures from "./opening_pictures.js";
import { put as put_backdrop } from "./backdrop.js";
import { uploading } from "./uploading.js";
/** @import { Parts } from "../in_page/program.js" */

const picture_of = (/** @type {string} */ svg, /** @type {number} */ w, /** @type {number} */ h) => ({ address: URL.createObjectURL(new Blob([svg], { type: "image/svg+xml" })), w, h });

/** For in_page/presentation.lua. */
const bridge = {
	FILES, given_of, native, picture_of, put_backdrop,
	addressed: (/** @type {unknown} */ pictures) => pictures,
	picture_in: (/** @type {any} */ view, /** @type {string} */ name) => view.pictures?.(name) ?? view.large?.(name)?.picture,
	large_in: (/** @type {any} */ view, /** @type {string} */ name) => large_of(view.large?.(name)?.stepped),
	document_in: (/** @type {any} */ view, /** @type {string} */ name) => view.documents?.(name),
	difference: (/** @type {import("../ui/field.js").Field} */ field) => field.difference(),
	read_only: (/** @type {any} */ { key, look, letters, field }) => ({ kind: "text", key, look, letters, text: field.text(), coloring: field.coloring }),
	is_text: (/** @type {EventTarget | undefined} */ node) => node instanceof HTMLInputElement || node instanceof HTMLTextAreaElement,
	show_line(/** @type {HTMLTextAreaElement} */ node, /** @type {number} */ line) {
		const lines = node.value.split("\n"), from = lines.slice(0, line - 1).reduce((sum, one) => sum + one.length + 1, 0);
		node.focus();
		node.setSelectionRange(from, from + (lines[line - 1]?.length ?? 0));
		// Browsers don't agree on whether selecting scrolls. Without long lines this is the place.
		node.scrollTop = (line - 0.5) / lines.length * node.scrollHeight - node.clientHeight / 2;
	},
	pick_files(/** @type {(given: import("../window/transfer.js").GivenFiles) => void} */ take) {
		const input = document.createElement("input");
		input.type = "file";
		input.multiple = true;
		input.addEventListener("change", () => take(given_files(Array.from(input.files ?? []))));
		input.click();
	},
};

/** @type {any} Where what is here has other fields than what Lua has under that name: pictures have an address instead of pixels, and a text field has its text as a string. */
const parts = {
	FILES, side, buffers, bridge, picture_of,
	// Texts are as large as the fonts of the settings make them; the browser has the rest.
	person_of: (/** @type {() => import("./seen.js").Seen} */ seen) => ({ rtl: false, has_weights: true, style: (/** @type {number} */ size) => ({ size: size * (seen().font?.size ?? 1) }) }),
	letters: (/** @type {number} */ size) => ({ size }),
	colorer: (/** @type {import("../in_page/program.js").Color} */ color) => ({ open: (/** @type {string} */ language, /** @type {unknown} */ _, /** @type {string | undefined} */ around) => ({ ask: (/** @type {string} */ text, /** @type {any} */ told) => color({ language, around, text }, told) }) }),
	help_with: (/** @type {import("../ui/field.js").Field} */ field, /** @type {any} */ helping) => field.help_with(helping),
	uploading(/** @type {Parameters<typeof uploading>[0]} */ o) {
		const own = uploading(o);
		return { stop: own.stop, add_from(/** @type {Partial<import("../window/transfer.js").GivenFiles>} */ { files = [] }, /** @type {string} */ folder_at, /** @type {any} */ from, /** @type {string} */ picture_name) {
			if (files.length > 0) own.add(files.map((one) => one.is_bare && one.file ? { ...one, name: picture_name + one.name.replace(/^[^.]*/, "") } : one), folder_at, from);
			return files.length > 0;
		} };
	},
	opening_pictures: (/** @type {any} */ o) => opening_pictures({ ...o, edits: o.edits && new Promise(o.edits) }),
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
	framed_pdf,
};
start(/** @type {any} */ (window), /** @type {Parts} */ (parts));
