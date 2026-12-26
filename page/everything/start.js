// The program in a browser: the windows of things (lua/everything/thing_window.lua), shown by page_presentation.js. What things are, and what can be seen of them, comes from the computer; everything else is done here.
//
// The address of the page says which window is active: after "?" is the address of its thing, as lua/web/reaching.lua has it. So each has a link of its own, and the browser goes back and forth between them.
// What belongs only to the UI, such as how far somebody has scrolled, is kept for each thing, also after its window was closed.
import * as described from "../web/described.js";
import file_types from "../files/file_types.js";
import folder_types from "../folders/folder_types.js";
import * as bindings from "../ui/bindings.js";
import * as file_carried from "../files/file_carried.js";
import * as following from "./following.js";
import * as json from "../web/json.js";
import * as looking from "./look_layers.js";
import * as looks from "../ui/looks.js";
import * as reaching from "./reach.js";
import * as arounds from "./around.js";
import * as handed from "./handed.js";
import * as shipped from "./shipped.js";
import * as finders from "./finder.js";
import * as search_carried from "./search_carried.js";
import * as slots from "../actions/slots.js";
import * as thing_windows from "./thing_window.js";
import * as usages from "../actions/usage.js";
import * as thing from "./thing.js";
import * as tiles_carried from "../picture/tiles_carried.js";
import * as languages from "../writing/languages.js";
import folder from "./ways/folder.js";
import opening_pictures from "./opening_pictures.js";
import picture from "./ways/picture.js";
import smalls_of from "./smalls.js";
import text from "./ways/text.js";
import unknown from "./ways/unknown.js";
import { begin, side } from "../web/asking.js";
import { presentation } from "./page_presentation.js";
/** @import { Picture } from "../ui/markup.js" */
/** @import { Thing } from "./thing.js" */
/** @import { Seen } from "./seen.js" */
/** @import { Own, Program } from "./thing_window.js" */
/** @import { Way } from "./way.js" */
/** @import { Match, Search } from "./search.js" */
/** @import { Part, Result } from "../results.js" */

/** How large thumbnails are (device pixels), and how many windows there are at most where only one is seen at a time. */
const SMALL = 320, MOST_HIDDEN = 8;

/** look: the person's look.json. begins: the address of what the page shows if its own says nothing. name: what the outermost folder is called. @type {{ look: string | null, begins: string, name: string }} */
const first = JSON.parse(document.querySelector('head > script[type="application/json"]')?.textContent ?? "{}");

const types = described.with(new Map(), [folder_types, file_types]);
const reach = reaching.there(types);
const now_ms = () => performance.now();
/** Each function has one time; another one replaces it, and none takes it away. @type {Map<() => void, ReturnType<typeof setTimeout>>} */
const waking = new Map();
/**
 * @param {() => void} act
 * @param {number | undefined} time
 */
function wake(act, time) {
	clearTimeout(waking.get(act));
	waking.delete(act);
	if (time === undefined) return;
	waking.set(act, setTimeout(() => {
		waking.delete(act);
		act();
	}, time - now_ms()));
}
const follow = following.new({ reach, path_of: () => undefined, now_ms, wake });

/** @param {string} image an SVG */
const address_of = (image) => URL.createObjectURL(new Blob([image], { type: "image/svg+xml" }));
const blank = { address: address_of('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>'), w: 1, h: 1 };
/** @type {Map<string, Picture>} */
const checkers = new Map();

/** Texts are as large as the fonts of the settings make them; the browser has the rest. @param {() => Seen} seen */
const person_of = (seen) => ({ rtl: false, has_weights: true, style: (/** @type {number} */ size) => ({ size: size * (seen().font?.size ?? 1) }) });

const carrying = side();
/** @param {Thing} part */
const file_of = ({ value }) => file_carried.File(carrying).read({ is: "object", fields: value });

const look = looking.new(shipped.look);
if (first.look) try {
	/** @type {string[]} */
	const faults = [];
	look.set(looking.read(first.look, faults));
	if (faults.length > 0) console.warn(`Ignored in look.json: ${faults.join("; ")}`);
} catch (error) {
	console.warn("Can't read look.json, so the usual appearance is shown.", error);
}
// Browsers can blur what is behind a window.
look.blurs(true);
const is_dark = matchMedia("(prefers-color-scheme: dark)");
look.by_desktop(is_dark.matches);
is_dark.addEventListener("change", () => look.by_desktop(is_dark.matches));
/**
 * How a thing looks here, where nothing lies behind the page that could be seen through it.
 * @param {string | undefined} type
 * @param {string | undefined} at
 * @returns {Seen}
 */
function seen(type, at) {
	const own = look.seen(type, at);
	return own.behind === "nothing" ? { ...own, behind: "color" } : own;
}

// These keys are the browser's: its zoom also enlarges the menus, and it reloads the page.
const bound = bindings.bind(shipped.bindings, new Map(["larger", "smaller", "reset_zoom", "reload"].map((id) => [id, []])));
// What isn't there in a page yet, or needs more than reading.
const WITHOUT = ["quit", "edit_look", "look_dark", "look_light", "look_desktop", "more_clear", "all_clear", "less_clear", "behind_nothing", "behind_color", "behind_checkerboard", "edit", "take", "put", "save_copy", "sort", "filter", "layout", "marking_opacity", "filter_always"];
const people = new Map([...shipped.people].filter(([id, one]) => !one.of_interface && !WITHOUT.includes(id)));

/** @param {string} at */
const link_to = (at) => `?${encodeURI(at)}`;
const wanted = () => location.search ? decodeURIComponent(location.search.slice(1)) : first.begins;

// Windows ------------------------------------------------------------------------------------------------------------

/** By the address of the thing, which is also what the window is called for the presentation. @type {Map<string, Own>} */
const windows = new Map();
/** What each had, with those that are gone. @type {Map<string, json.Json>} */
const kept = new Map();
// Each connection has a path of its own, and all of them share the storage.
const STORED = `windows ${location.pathname}`;
/** The last ones that were open, the active one last. @type {string[]} */
let were_open = [];
try {
	const [value] = json.read(sessionStorage.getItem(STORED) ?? "null");
	if (typeof value === "object" && value.is === "object") {
		const { open, kept: all } = Object.fromEntries(value.fields);
		if (typeof all === "object" && all.is === "object") for (const [at, one] of all.fields) kept.set(at, one);
		if (typeof open === "object" && open.is === "list") were_open = open.items.filter((one) => typeof one === "string");
	}
} catch (error) {
	console.warn("Can't read what was kept.", error);
}
function save() {
	for (const [at, own] of windows) kept.set(at, own.out());
	/** @type {json.Json} */
	const value = { is: "object", fields: new Map([["open", { is: "list", items: [...windows.keys()] }], ["kept", { is: "object", fields: kept }]]) };
	sessionStorage.setItem(STORED, json.write(value));
}
addEventListener("pagehide", save);

/** @param {string} at */
const name_of = (at) => thing.place_of(at)[1] ?? first.name;
/**
 * The folders that it's in, the outermost first.
 * @param {string} at
 */
function above(at) {
	/** @type {{ name: string, to: string }[]} */
	const out = [];
	for (let [place] = thing.place_of(at); place !== undefined; [place] = thing.place_of(place)) out.unshift({ name: name_of(place), to: link_to(place) });
	return out;
}

const shown = presentation({
	log: console.warn, bindings: bound,
	activated(at) {
		dress();
		if (at === undefined) return go(first.begins);
		// The active one is the last in what is kept.
		const own = windows.get(at);
		if (own && windows.delete(at)) windows.set(at, own);
		document.title = name_of(at);
		if (at !== wanted()) history.replaceState(null, "", link_to(at));
	},
});
/** What is behind the windows, and what a page of one is on. A look can be transparent, for the desktop behind a window; here it's this. */
function dress() {
	const { style } = document.documentElement;
	style.background = looks.hex(0xff000000 + seen(undefined, undefined).colors.fill % 2 ** 24);
	style.colorScheme = look.is_dark() ? "dark" : "light";
}
dress();
is_dark.addEventListener("change", dress);

/** @type {Way[]} */
const ways = [];
const cannot = "This device can only read.";
const usage = usages.new(new Map(), () => {});

const smalls = smalls_of({ reach, types, ways, side: () => SMALL, most_bytes: 0, follow });

/** @typedef {import("./look_layers.js").Partial} Partial */
/** @type {() => Partial} */
const nothing_said = () => ({ colors: new Map(), opacity: new Map(), contrast: new Map(), sizes: new Map(), behind: undefined, blur: undefined, through: undefined, sort: undefined, filter: undefined, layout: undefined, help: new Map(), font: undefined, code_font: undefined });
// How folders are sorted, filtered and laid out is only changed for this tab: the computer's look.json stays as it is.
/**
 * @param {string} at
 * @param {(partial: Partial) => void} f
 * @returns {[undefined, string]}
 */
function change(at, f) {
	const layers = look.own(), one = layers.things.get(at) ?? nothing_said();
	f(one);
	layers.things.set(at, one);
	look.set(layers);
	keep_arranged();
	return [undefined, ""];
}
/**
 * @param {string} at
 * @param {string} what "sort", "filter" or "layout"
 * @returns {[undefined, string]}
 */
function for_folders(at, what) {
	const layers = look.own(), from = layers.things.get(at);
	if (what === "sort") layers.all.sort = from?.sort;
	else if (what === "layout") layers.all.layout = from?.layout;
	else layers.all.filter = from?.filter;
	for (const one of layers.things.values()) {
		if (what === "sort") one.sort = undefined;
		else if (what === "layout") one.layout = undefined;
		else one.filter = undefined;
	}
	look.set(layers);
	keep_arranged();
	return [undefined, ""];
}
const ARRANGED = `arranged ${location.pathname}`;
function keep_arranged() {
	const { all, things } = look.own();
	/** @type {[string, Partial][]} */
	const each = [["", all], ...things];
	const said = each.map(([at, { sort, filter, layout }]) => [at, sort && [...sort], filter && [...filter], layout && [...layout]]);
	sessionStorage.setItem(ARRANGED, JSON.stringify(said));
}
try {
	/** @type {[string, [string, string][] | null, [string, string][] | null, [string, string][] | null][]} */
	const said = JSON.parse(sessionStorage.getItem(ARRANGED) ?? "[]");
	const layers = look.own();
	for (const [at, sort, filter, layout] of said) {
		const one = at === "" ? layers.all : layers.things.get(at) ?? nothing_said();
		if (sort) one.sort = new Map(sort);
		if (filter) one.filter = new Map(filter);
		if (layout) one.layout = new Map(layout);
		if (at !== "") layers.things.set(at, one);
	}
	look.set(layers);
} catch (error) {
	console.warn("Can't read how folders were sorted.", error);
}

/** In seconds since 1970, with the midnight of this device. */
function clock() {
	const now = new Date();
	return { now: now.getTime() / 1000, midnight: new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime() / 1000 };
}

const bytes = ["byte", "kilobyte", "megabyte", "gigabyte", "terabyte"].map((unit, i) => new Intl.NumberFormat(undefined, { style: "unit", unit, unitDisplay: i ? "short" : "long", maximumFractionDigits: i ? 1 : 0 }));
const times = new Intl.DateTimeFormat(undefined, { dateStyle: "medium", timeStyle: "short" });
/**
 * As words.of in lua/everything/words.lua, in the browser's language.
 * @param {string} name
 * @param {json.Json | undefined} value
 */
function written(name, value) {
	if (typeof value === "string") return value;
	if (typeof value !== "number") return undefined;
	if (name.endsWith("_unix_seconds")) return times.format(value * 1000);
	if (!name.endsWith("_bytes")) return value.toLocaleString();
	const unit = Math.min(bytes.length - 1, Math.floor(Math.log10(Math.max(value, 1)) / 3));
	return bytes[unit]?.format(value / 1000 ** unit);
}

/** @type {Program} */
const program = {
	reach, types, ways, people, bindings: bound, follow, look: { ...look, has_own: () => false, said: () => undefined, again_from: () => undefined, seen, change, for_folders },
	files_at: () => undefined, indexing_of: () => undefined, clock, written, cut: { has: () => false, begin: () => () => {}, stop: () => undefined }, stop_copying: () => false,
	link_to: ({ at }) => link_to(at), applied: () => undefined, path_of: () => undefined, says_of: () => undefined, file_with: () => undefined,
	add() {}, kept_at_once() {}, edited() {}, texts: () => new Map(), adopt() {}, open_look() {}, first_slots: shipped.slots, layout: arounds.nothing,
	doing: { actions_of: () => [], move: (_, _to, _verb, told) => told(undefined, cannot), copy(_, _to, told) {
		told(undefined, cannot);
		return { stop() {} };
	}, remove: (_, told) => told(undefined, cannot), add: (_, _content, _to, told) => told(undefined, cannot, ""), put_in_trash: (_, _bytes, told) => told(cannot), again: () => undefined },
	small: smalls.small, small_again: smalls.again, usage, slots: slots.new({ count: 8, usage, state: new Map(), changed() {} }), windows: shown.own, person_of, now_ms, log: console.warn, save,
	open: ({ at }) => go(at), open_as: ({ at }) => go(at), find, pick_folder: (_, got) => got(undefined), folders: () => 0, asked: undefined, offer: handed.offer, takes: () => undefined, take() {},
	gone(own, _, out) {
		for (const [at, one] of windows) if (one === own) {
			kept.set(at, out);
			windows.delete(at);
		}
		save();
		return true;
	},
	quit() {}, left() {}, restored() {}, came_forward() {},
};

/** @type {Search | undefined} */
let search;
/** @type {ReturnType<typeof finders.open>[0]} */
let finder;
/** @param {Own | undefined} from */
function find(from) {
	finder?.close();
	/** @param {string} at */
	const known = (at) => ({ at, name: name_of(at), is_folder: windows.get(at)?.folder() !== undefined, note: above(at).map(({ name }) => name).join(" / ") });
	const [mine, why] = finders.open({
		show: shown.own.open_palette, wants: "all", words: "", actions: () => from?.actions() ?? [], recent: () => [...new Set([...kept.keys(), ...windows.keys()])].reverse().map(known),
		look: (words, add, ended) => looked_for(words, add, ended), home: known(first.begins), open: go, picked() {},
		small(at) {
			const small = smalls.small_at(at);
			return small && { picture: small.picture, text: small.text };
		},
		seen: () => seen(undefined, undefined), blank, now_ms, takes: () => undefined, take() {}, closed: () => { if (finder === mine) finder = undefined; },
	});
	if (!mine) console.warn(why);
	finder = mine;
}
/**
 * As everything.looking does on the computer.
 * @type {Parameters<typeof finders.open>[0]["look"]}
 */
function looked_for(words, add, ended) {
	let running = { stop() {} };
	/** @param {Result<Part<Match>>} result */
	function hear(result) {
		if (result.is !== "done") return ended();
		const { items, list_more } = result.value;
		add(items.map(({ at, name, is_folder, places, line }) => ({ thing: { at, seen: at, type: is_folder ? "folders.folder.Subfolder" : "folders.folder.PlacedFile", name, value: new Map(), can: new Set() }, places, line })));
		if (list_more) running = list_more(hear);
		else ended();
	}
	if (search) running = search.find(words, hear);
	else ended();
	return { stop: () => running.stop() };
}

/** Those that are being opened. @type {Set<string>} */
const coming = new Set();
/**
 * Has the window of what is at that address in front, and makes it if there is none.
 * @param {string} at
 * @param {() => void} [then]
 */
function open(at, then = () => {}) {
	if (windows.has(at)) {
		shown.activate(at);
		return then();
	}
	if (coming.has(at)) return;
	coming.add(at);
	const name = name_of(at);
	/** @param {string} why */
	function fail(why) {
		coming.delete(at);
		console.warn(`${name}: ${why}`);
		const text = document.createElement("p");
		text.role = "alert";
		text.textContent = `${name}: ${why}`;
		document.body.append(text);
		setTimeout(() => text.remove(), 5000);
		then();
	}
	reach.find(at, (found) => {
		if (found.is !== "done") return fail("why" in found ? found.why : "");
		const one = thing.read(types, found.value.type, found.value.value);
		if (!one) return fail("unsupported type.");
		const own_name = one.name || name;
		shown.name({ id: at, above: () => above(at) });
		thing_windows.open(program, { at, seen: found.value.at, type: one.type, name: own_name, value: one.value, can: new Set() }, kept.get(at), (own, why) => {
			if (!own) return fail(why);
			coming.delete(at);
			windows.set(at, own);
			// Where only one is seen, the others are there so that going back takes no time.
			if (shown.is_single() && windows.size > MOST_HIDDEN) windows.values().next().value?.close();
			save();
			then();
		});
	});
}
/** @param {string} at */
function go(at) {
	if (at !== wanted()) history.pushState(null, "", link_to(at));
	open(at);
}
const follow_history = () => open(wanted());

begin("search", search_carried.Search(carrying), (found) => { if (found.is === "done") search = found.value; });
begin("tiles", tiles_carried.Tiles(carrying), (tiles) => {
	if (tiles.is !== "done") return void document.body.append("why" in tiles ? tiles.why : "");
	ways.push(folder({ blank }), picture({
		opener: opening_pictures({ tiles: tiles.value, file_of }),
		checkers(one, other) {
			const key = `${one} ${other}`, square = '<path d="M0 0h32v32H0zM32 32h32v32H32z"';
			const known = checkers.get(key) ?? { address: address_of(`<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><path fill="${looks.hex(other)}" d="M0 0h64v64H0z"/>${square} fill="${looks.hex(one)}"/></svg>`), w: 64, h: 64 };
			checkers.set(key, known);
			return known;
		},
	}), text({ languages: languages.shipped("", "", ""), colorer: { open: () => undefined } }), unknown());
	// One after the other, so that they lie as they did.
	const active = wanted(), all = shown.is_single() ? [] : were_open.filter((at) => at !== active);
	/** @param {number} i */
	const next = (i) => {
		const at = all[i];
		// Opening the others has changed the address.
		if (at === undefined) open(active);
		else open(at, () => next(i + 1));
	};
	next(0);
});
addEventListener("popstate", follow_history);

// A link to a thing is opened here, unless the person wants it elsewhere.
document.addEventListener("click", (e) => {
	const link = e.target instanceof Element ? e.target.closest("a") : null, to = link?.getAttribute("href");
	if (!to?.startsWith("?") || e.defaultPrevented || e.ctrlKey || e.metaKey || e.shiftKey || e.altKey) return;
	e.preventDefault();
	go(decodeURIComponent(to.slice(1)));
});
