// The program in a browser: one thing at a time, which fills the page. What it is, and what can be seen of it, comes from the computer; everything else is done here.
//
// The address of the page says what it shows: after "?" is the address of the thing, as lua/web/reaching.lua has it. So each has a link of its own, and the browser goes back and forth.
// Each step in its history has a number, under which is kept what belongs only to the UI, such as how far somebody has scrolled.
import * as described from "../web/described.js";
import file_types from "../files/file_types.js";
import folder_types from "../folders/folder_types.js";
import * as bindings from "../ui/bindings.js";
import * as changes from "../things/changes.js";
import * as file_carried from "../files/file_carried.js";
import * as following from "./following.js";
import * as json from "../web/json.js";
import * as keeping from "../ui/kept.js";
import * as kept_json from "../ui/kept_json.js";
import * as looking from "./look_layers.js";
import * as looks from "../ui/looks.js";
import * as reaching from "./reach.js";
import * as shipped from "./shipped.js";
import * as thing from "./thing.js";
import * as tiles_carried from "../picture/tiles_carried.js";
import * as languages from "../writing/languages.js";
import folder from "./ways/folder.js";
import opening_pictures from "./opening_pictures.js";
import picture from "./ways/picture.js";
import smalls_of from "./smalls.js";
import text from "./ways/text.js";
import unknown from "./ways/unknown.js";
import { BEGINS } from "./way.js";
import { begin, side } from "../web/asking.js";
import { sheets } from "../sheets.js";
import { show } from "../show.js";
/** @import { Page, Thing as Shown } from "../ui/things.js" */
/** @import { Result } from "../results.js" */
/** @import { Sheet } from "../ui/looks.js" */
/** @import { Picture } from "../ui/markup.js" */
/** @import { Thing } from "./thing.js" */
/** @import { Seen } from "./seen.js" */
/** @import { Around, View, Way } from "./way.js" */

/** How large thumbnails are (device pixels), and for how long nothing happens before what is kept is written (ms). */
const SMALL = 320, SAVED_AFTER = 300;

/** look: the person's look.json. begins, name: the address of what the page shows if its own says nothing, and what that is called. @type {{ look: string | null, begins: string, name: string }} */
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

const person = { rtl: false, has_weights: true, style: (/** @type {number} */ size) => ({ size }) };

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

const bound = bindings.bind(shipped.bindings, new Map());

/** @param {string} at */
const link_to = (at) => `?${encodeURI(at)}`;
const wanted = () => location.search ? decodeURIComponent(location.search.slice(1)) : first.begins;

/** What was kept by an earlier page in this tab. */
function read_kept() {
	const [value] = json.read(sessionStorage.getItem("kept") ?? "null");
	try {
		return value === undefined || typeof value === "object" && value.is === "null" ? undefined : kept_json.read(value);
	} catch (error) {
		console.warn(error);
		return undefined;
	}
}
const kept = keeping.new(read_kept());

// What is shown ------------------------------------------------------------------------------------------------------

const noted = new changes.Changes();
/** number: of the step in the history. trouble: why there is nothing to see. @type {{ at: string, number: number, name: string, view: View | undefined, trouble: string | undefined, stops: (() => void)[] }} */
let now = { at: wanted(), number: 0, name: "", view: undefined, trouble: undefined, stops: [] };
/** A number for each time that something is opened, so that only the last one counts. */
let turn = 0;
/** @type {() => void} */
let keep = () => {};

/** @param {string} at */
const name_of = (at) => thing.place_of(at)[1] ?? (at === first.begins ? first.name : "");

/**
 * The folders that it's in, the outermost first.
 * @param {string} at
 */
function above(at) {
	/** @type {{ at: string, name: string }[]} */
	const out = [];
	for (let [place] = thing.place_of(at); place !== undefined; [place] = thing.place_of(place)) out.unshift({ at: place, name: name_of(place) });
	return out;
}

/** @type {WeakMap<Sheet, Sheet>} */
const sheets_with_path = new WeakMap();
/**
 * The look of a view, with rules for what is above it.
 * @param {Sheet} sheet
 */
function with_path(sheet) {
	const known = sheets_with_path.get(sheet);
	if (known) return known;
	const out = looks.sheet(new Map([...sheet,
		["path", { lay: { kind: "across", gap: 0.5 }, across: 0.5, down: 0.375 }],
		["above", { down: 0.25, when: [{ hovered: true, solid: 0.7 }] }],
		["here", { weight: 600, down: 0.25 }],
	]));
	sheets_with_path.set(sheet, out);
	return out;
}

/** @returns {Page} */
function page() {
	noted.read("");
	const { at, number, name, view, trouble } = now;
	/** @type {Page} */
	const own = view?.page() ?? { title: name, look: seen(undefined, undefined).unknown, top: [], main: { kind: "text", key: "", text: trouble ?? "Loading…", live: "status" } };
	const sheet = with_path(own.look), rule = (/** @type {string} */ one) => sheet.get(one);
	/** @type {Shown[]} */
	const path = above(at).map((one) => ({ kind: "link", key: one.at, look: rule("above"), text: one.name, to: link_to(one.at) }));
	path.push({ kind: "heading", key: "name", look: rule("here"), text: own.title || name });
	let { main } = own;
	// What can't be changed is a text, and no field.
	if (main.kind === "field" && !main.field.can_change()) main = { kind: "text", key: "", look: main.look, letters: main.letters, text: main.field.text() };
	return { ...own, look: sheet, top: [{ kind: "group", is_navigation: true, key: "path", label: "Path", look: rule("path"), children: path }, ...own.top], main: { ...main, key: String(number) } };
}

// Opening ------------------------------------------------------------------------------------------------------------

/** @type {Way[]} */
const ways = [];

/**
 * @param {Thing} one
 * @param {Thing} part
 * @param {number} number
 * @param {(() => void)[]} stops
 * @returns {Around}
 */
function around(one, part, number, stops) {
	const cannot = { is: /** @type {const} */ ("failed"), why: "This device can only read." };
	/**
	 * @param {string} at
	 * @param {string} name
	 * @param {json.Json | undefined} given
	 * @param {(result: Result<string>) => void} hear
	 */
	const read = (at, name, given, hear) => void reach.call(at, name, given, (got) => {
		if (got.is !== "done") return hear(got);
		hear(typeof got.value.value === "string" ? { is: "done", value: got.value.value } : { is: "failed", why: "It has no readable content." });
	});
	return {
		thing: one, part, at: () => one.at, saved: undefined, frame: undefined, applied: undefined, reach, types, person, kept: kept.under(String(number)), now_ms, seen, link_to: ({ at }) => link_to(at),
		log: console.warn, say: (text) => { if (text) console.info(text); },
		begins: (hear) => read(part.seen, "read_part", { is: "object", fields: new Map([["from_byte", 0], ["count_bytes", BEGINS]]) }, hear),
		read: (hear) => read(part.seen, "read", undefined, hear),
		read_again: (hear) => void reach.find(one.at, (found) => {
			if (found.is !== "done") return hear(found);
			const there = thing.read(types, found.value.type, found.value.value), its = there && thing.part(types, there, part.type);
			if (!its) return hear({ is: "failed", why: "The file was replaced by something else." });
			read(its.seen, "read", undefined, hear);
		}),
		replace: (_, hear) => hear(cannot), add() {}, put_in_trash: (_, told) => told(cannot.why),
		note() {}, did() {}, copy() {}, edited() {}, keep() {},
		label: (id) => shipped.people.get(id)?.label ?? id, key: () => undefined,
		follow: (folder_at, hear) => void stops.push(follow(folder_at, undefined, hear)),
		small: smalls.small, small_again: smalls.again,
		opens: (press) => bindings.has(bound, "open", "thing", bindings.of_press(press)),
		run(id, all) {
			const [wanted] = all;
			if (id === "open" && wanted) go(wanted.at);
		},
	};
}

/**
 * Shows what is at that address. What was there stays until then.
 * @param {string} at
 * @param {number} number
 */
function open(at, number) {
	const mine = ++turn;
	/** @type {(() => void)[]} */
	const stops = [];
	/**
	 * @param {string} name
	 * @param {View | undefined} view
	 * @param {string} [trouble]
	 */
	function put(name, view, trouble) {
		if (mine !== turn) {
			view?.close(() => {});
			return stops.forEach((stop) => stop());
		}
		keep();
		const before = now;
		now = { at, number, name, view, trouble, stops };
		before.view?.close(() => {});
		for (const stop of before.stops) stop();
		noted.wrote("");
	}
	reach.find(at, (found) => {
		const [folder_at] = thing.place_of(at), name = name_of(at);
		if (found.is !== "done") return put(name, undefined, "why" in found ? found.why : "");
		const one = thing.read(types, found.value.type, found.value.value);
		if (!one) return put(name, undefined, "Can't show this: unsupported type.");
		one.name ||= name;
		/** @param {number} i */
		const ask = (i) => {
			const way = ways[i], part = way && thing.part(types, one, way.shows);
			if (!way) return put(one.name, undefined, `Can't show “${one.name}”: unsupported file type.`);
			if (!part) return ask(i + 1);
			way.open(around(one, part, number, stops), (view) => {
				if (!view) return ask(i + 1);
				put(one.name, view);
				if (folder_at !== undefined && way.shows === "files.file.File") stops.push(follow(folder_at, one.name, view.looked));
			});
		};
		ask(0);
	});
}

function next_number() {
	const number = Number(sessionStorage.getItem("last number") ?? 0) + 1;
	sessionStorage.setItem("last number", String(number));
	return number;
}
/** @param {string} at */
function go(at) {
	const number = next_number();
	history.pushState({ number }, "", link_to(at));
	open(at, number);
}
/** Where the browser is in its history by now. */
function follow_history() {
	/** @type {unknown} */
	const state = history.state;
	let number = typeof state === "object" && state !== null && "number" in state && typeof state.number === "number" ? state.number : undefined;
	if (number === undefined) history.replaceState({ number: number = next_number() }, "");
	open(wanted(), number);
}

const smalls = smalls_of({ reach, types, ways, side: () => SMALL, most_bytes: 0, follow });

begin("tiles", tiles_carried.Tiles(carrying), (tiles) => {
	if (tiles.is !== "done") {
		now = { ...now, trouble: "why" in tiles ? tiles.why : "" };
		return noted.wrote("");
	}
	ways.push(folder({ blank }), picture({
		opener: opening_pictures({ tiles: tiles.value, file_of }),
		checkers(one, other) {
			const key = `${one} ${other}`, square = '<path d="M0 0h32v32H0zM32 32h32v32H32z"';
			const known = checkers.get(key) ?? { address: address_of(`<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><path fill="${looks.hex(other)}" d="M0 0h64v64H0z"/>${square} fill="${looks.hex(one)}"/></svg>`), w: 64, h: 64 };
			checkers.set(key, known);
			return known;
		},
	}), text({ languages: languages.shipped("", ""), colorer: { open: () => undefined } }), unknown());
	follow_history();
});
addEventListener("popstate", follow_history);

// A link to a thing is opened here, unless the person wants it elsewhere.
document.addEventListener("click", (e) => {
	const link = e.target instanceof Element ? e.target.closest("a") : null, to = link?.getAttribute("href");
	if (!to?.startsWith("?") || e.defaultPrevented || e.ctrlKey || e.metaKey || e.shiftKey || e.altKey) return;
	e.preventDefault();
	go(decodeURIComponent(to.slice(1)));
});

const put_on = sheets((name) => now.view?.pictures?.(name));
/** @param {Page} page */
function wear(page) {
	// A look can be transparent, for the desktop behind a window. Here, its own paper is behind it, and not the white of the browser.
	const { style } = document.documentElement;
	style.background = looks.hex(0xff000000 + seen(undefined, undefined).colors.fill % 2 ** 24);
	style.colorScheme = look.is_dark() ? "dark" : "light";
	return put_on(page);
}
/** @type {ReturnType<typeof setTimeout> | undefined} */
let timer;
function save() {
	clearTimeout(timer);
	timer = undefined;
	keep();
	sessionStorage.setItem("kept", json.write(kept_json.write(kept.out())));
}
keep = show({
	kept, page, wear,
	pictures: (name) => now.view?.large?.(name)?.picture ?? now.view?.pictures?.(name),
	stepped: (name) => now.view?.large?.(name)?.stepped,
	noted() {
		timer ??= setTimeout(save, SAVED_AFTER);
	},
});
addEventListener("pagehide", save);
