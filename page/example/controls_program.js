// The controls in a page of their own, as examples/controls.lua has them in a window.
import { Changes } from "../things/changes.js";
import * as controls_page from "./controls_page.js";
import look from "./controls_look.js";
import * as keeping from "../ui/kept.js";
import { show } from "../show.js";
/** @import { Source } from "../ui/control.js" */

/**
 * @param {string[]} keys
 * @returns {Source}
 */
function source_of(keys) {
	return {
		count: () => keys.length,
		key_at: (index) => keys[index - 1],
		index_of: (key) => [Math.max(1, keys.indexOf(key) + 1), keys.includes(key)],
		name: (key) => key,
	};
}

const noted = new Changes(), kept = keeping.new();
const now_ms = () => performance.now();
let last = "Nothing yet";
/** @param {string} what */
function did(what) {
	last = what;
	noted.wrote("last");
}
const page = controls_page.new({
	values: { wrap: true, size: "Medium", number: "50", naming: false },
	last: () => last,
	did,
	set(what) {
		noted.wrote("values");
		did(what);
	},
	read: (name) => noted.read(name),
	sizes: source_of(["Small", "Medium", "Large"]),
	numbers: source_of(Array.from({ length: 200 }, (_, i) => `${i + 1}`)),
	name: kept.field("name", { now_ms, text: "Untitled" }),
	text: kept.field("text", { now_ms, multiline: true, text: "A text of several lines. It breaks where the window ends.\n".repeat(40) }),
});
show({ kept, page: () => page(look), wear: () => false });
