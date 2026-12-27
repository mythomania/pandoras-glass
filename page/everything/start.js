// Starts the program in a browser (lua/everything/page_program.lua) with `window`, and with what is written in JavaScript here.
import start from "./page_program.js";
import { FILES } from "../window/transfer.js";
import { side } from "../web/asking.js";
import { dragged, downloading } from "./downloading.js";
import { offer } from "./handed.js";
import drawing_documents from "./drawing_documents.js";
import { look_here } from "./look_here.js";
import opening_models from "./opening_models.js";
import opening_pictures from "./opening_pictures.js";
import { presentation } from "./page_presentation.js";
import { there } from "./reach.js";
import { unsaved } from "./unsaved.js";
import { uploading } from "./uploading.js";
/** @import { Parts } from "./page_program.js" */

/** @type {any} Where what is here has other fields than what Lua has under that name: pictures have an address instead of pixels, and a text field has its text as a string. */
const parts = {
	FILES, side, look_here, downloading, reach: there, presentation,
	picture_of: (/** @type {string} */ svg, /** @type {number} */ w, /** @type {number} */ h) => ({ address: URL.createObjectURL(new Blob([svg], { type: "image/svg+xml" })), w, h }),
	// Texts are as large as the fonts of the settings make them; the browser has the rest.
	person_of: (/** @type {() => import("./seen.js").Seen} */ seen) => ({ rtl: false, has_weights: true, style: (/** @type {number} */ size) => ({ size: size * (seen().font?.size ?? 1) }) }),
	letters: (/** @type {number} */ size) => ({ size }),
	colorer: (/** @type {import("./page_program.js").Color} */ color) => ({ open: (/** @type {string} */ language, /** @type {unknown} */ _, /** @type {string | undefined} */ around) => ({ ask: (/** @type {string} */ text, /** @type {any} */ told) => color({ language, around, text }, told) }) }),
	help_with: (/** @type {import("../ui/field.js").Field} */ field, /** @type {any} */ helping) => field.help_with(helping),
	offer: (/** @type {any} */ things, /** @type {string} */ verb, /** @type {any} */ types) => offer(things, verb, dragged(types, things)),
	unsaved(/** @type {string} */ share) {
		const own = unsaved(share);
		return { ...own, keep: (/** @type {string} */ at, /** @type {any} */ out, /** @type {Map<string, import("../ui/field.js").Field>} */ typed) => own.keep(at, out, new Map([...typed].map(([name, field]) => [name, field.on.text]))) };
	},
	uploading(/** @type {Parameters<typeof uploading>[0]} */ o) {
		const own = uploading(o);
		return { stop: own.stop, add_from(/** @type {Partial<import("../window/transfer.js").GivenFiles>} */ { files = [] }, /** @type {string} */ folder_at, /** @type {any} */ from) {
			if (files.length > 0) own.add(files, folder_at, from);
			return files.length > 0;
		} };
	},
	opening_pictures: (/** @type {any} */ o) => opening_pictures({ ...o, edits: o.edits && new Promise(o.edits) }),
	drawing_documents,
	opening_models: (/** @type {any} */ o) => opening_models({ ...o, models: new Promise(o.models) }),
};
start(/** @type {any} */ (window), /** @type {Parts} */ (parts));
