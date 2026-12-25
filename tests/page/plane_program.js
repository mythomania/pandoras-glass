// The page of tests/plane_test.lua, with plane.lua's description.
import { Changes } from "./things/changes.js";
import * as keeping from "./ui/kept.js";
import * as plane_page from "./tests/page/plane.js";
import { show } from "./show.js";

// JSON knows no maps.
const saved = JSON.parse(sessionStorage.getItem("kept") ?? "null", (_, value) => Array.isArray(value?.entries) ? new Map(value.entries) : value);
const kept = keeping.new(saved ?? undefined), noted = new Changes();
let turned = 0;
const list = plane_page.list(kept), plane = kept.plane("map"), [area, give] = plane_page.areas(plane, noted), model = {
	list, area, give,
	plane, w: 1200, h: 1800,
	turned: () => (noted.read("turned"), turned),
	/** @param {number} by */
	turn(by) { turned += by; noted.wrote("turned"); },
};
const keep = show({ kept, page: () => plane_page.page(model), styles: new Map(), pictures: () => ({ address: "map.bmp", w: 12, h: 18 }) });
Object.assign(globalThis, { area, chosen: () => list.chosen().join(" ") || "none", keep: () => {
	keep();
	sessionStorage.setItem("kept", JSON.stringify(kept.out(), (_, value) => value instanceof Map ? { entries: [...value] } : value));
} });
