// Starts the program in a browser (lua/in_page/program.lua) with `window`, and with what is written in JavaScript here.
import start from "../in_page/program.js";
import { FILES } from "../window/transfer.js";
import { buffers, side } from "../web/asking.js";
import { dragged, downloading } from "./downloading.js";
import opening_pictures from "./opening_pictures.js";
import { presentation } from "./page_presentation.js";
import { uploading } from "./uploading.js";
/** @import { Parts } from "../in_page/program.js" */

/** @type {any} Where what is here has other fields than what Lua has under that name: pictures have an address instead of pixels, and a text field has its text as a string. */
const parts = {
	FILES, side, buffers, downloading, dragged, presentation,
	picture_of: (/** @type {string} */ svg, /** @type {number} */ w, /** @type {number} */ h) => ({ address: URL.createObjectURL(new Blob([svg], { type: "image/svg+xml" })), w, h }),
	// Texts are as large as the fonts of the settings make them; the browser has the rest.
	person_of: (/** @type {() => import("./seen.js").Seen} */ seen) => ({ rtl: false, has_weights: true, style: (/** @type {number} */ size) => ({ size: size * (seen().font?.size ?? 1) }) }),
	letters: (/** @type {number} */ size) => ({ size }),
	colorer: (/** @type {import("../in_page/program.js").Color} */ color) => ({ open: (/** @type {string} */ language, /** @type {unknown} */ _, /** @type {string | undefined} */ around) => ({ ask: (/** @type {string} */ text, /** @type {any} */ told) => color({ language, around, text }, told) }) }),
	help_with: (/** @type {import("../ui/field.js").Field} */ field, /** @type {any} */ helping) => field.help_with(helping),
	uploading(/** @type {Parameters<typeof uploading>[0]} */ o) {
		const own = uploading(o);
		return { stop: own.stop, add_from(/** @type {Partial<import("../window/transfer.js").GivenFiles>} */ { files = [] }, /** @type {string} */ folder_at, /** @type {any} */ from) {
			if (files.length > 0) own.add(files, folder_at, from);
			return files.length > 0;
		} };
	},
	opening_pictures: (/** @type {any} */ o) => opening_pictures({ ...o, edits: o.edits && new Promise(o.edits) }),
	canvas_shown: (/** @type {() => unknown} */ is, /** @type {(w: number, h: number) => void} */ wants, /** @type {(node: HTMLCanvasElement) => void} */ put) => ({ is, put, wants }),
	picture_at: (/** @type {string} */ address, /** @type {number} */ w, /** @type {number} */ h) => ({ address, w, h }),
};
start(/** @type {any} */ (window), /** @type {Parts} */ (parts));
