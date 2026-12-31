// The page of lua/pdog_tests/by_hand/plane_test.lua, with plane.lua's description.
import { ChangeLog } from "./object_store/change_tracking.js";
import * as keeping from "./ui/persistent_state.js";
import * as plane_page from "./pdog_tests/page/plane.js";
import * as showing from "./browser_client/dom_renderer.js";
import { native } from "./native.js";

// JSON knows no maps.
const saved = JSON.parse(sessionStorage.getItem("kept") ?? "null", (_, value) => Array.isArray(value?.entries) ? new Map(value.entries) : value);
const kept = keeping.new(saved ?? undefined), noted = new ChangeLog();
let turned = 0;
const list = plane_page.list(kept), plane = kept.get_plane_view("map"), [area, give] = plane_page.areas(plane, noted), model = {
	list, area, give,
	plane, w: 1200, h: 1800,
	turned: () => (noted.record_read("turned"), turned),
	/** @param {number} by */
	turn(by) { turned += by; noted.record_change("turned"); },
};
const { keep } = showing.new(window, native, { kept, page: () => plane_page.page(model), root: document.body, prefix: "", signal: new AbortController().signal, wear: () => false,
	pictures: () => ({ url: "map.bmp", width: 12, height: 18 }), large: () => undefined, drawn: () => undefined, share: () => 1 });
Object.assign(globalThis, { area, chosen: () => list.list_selected_keys().join(" ") || "none", keep: () => {
	keep();
	sessionStorage.setItem("kept", JSON.stringify(kept.create_saved_state(), (_, value) => value instanceof Map ? { entries: [...value] } : value));
} });
