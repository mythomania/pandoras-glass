// The program in a browser: the windows of things (lua/everything/thing_window.lua), shown by page_presentation.js. What things are, and what can be seen of them, comes from the computer; everything else is done here.
//
// The address of the page says which window is active: after "?" is the address of its thing, as lua/web/reaching.lua has it. So each has a link of its own, and the browser goes back and forth between them.
// What belongs only to the UI, such as how far somebody has scrolled, is kept for each thing, also after its window was closed.
import * as described from "../web/described.js";
import file_types from "../files/file_types.js";
import folder_types from "../folders/folder_types.js";
import * as bindings from "../ui/bindings.js";
import * as file_carried from "../files/file_carried.js";
import * as folder_carried from "../folders/folder_carried.js";
import * as following from "./following.js";
import * as json from "../web/json.js";
import * as looking from "./look_layers.js";
import * as looks from "../ui/looks.js";
import * as reaching from "./reach.js";
import * as arounds from "./around.js";
import * as doings from "./doing.js";
import * as handed from "./handed.js";
import * as pasting from "./pasting.js";
import * as selections from "../window/selections.js";
import * as shipped from "./shipped.js";
import * as finders from "./finder.js";
import * as results from "../results.js";
import * as search_carried from "./search_carried.js";
import * as slots from "../actions/slots.js";
import * as thing_windows from "./thing_window.js";
import * as usages from "../actions/usage.js";
import * as thing from "./thing.js";
import * as model_views_carried from "./model_views_carried.js";
import * as picture_edits_carried from "./picture_edits_carried.js";
import * as text_colors_carried from "./text_colors_carried.js";
import * as text_helping_carried from "./text_helping_carried.js";
import * as tiles_carried from "../picture/tiles_carried.js";
import * as languages from "../writing/languages.js";
import * as outlines from "../writing/outlines.js";
import * as symbols from "./symbols.js";
import files_there from "./files_there.js";
import folder from "./ways/folder.js";
import * as model_way from "./ways/model.js";
import opening_models from "./opening_models.js";
import opening_pictures from "./opening_pictures.js";
import * as drawing_tools from "../drawings/tools.js";
import picture from "./ways/picture.js";
import smalls_of from "./smalls.js";
import text from "./ways/text.js";
import unknown from "./ways/unknown.js";
import { FILES } from "../window/transfer.js";
import { begin, side } from "../web/asking.js";
import { presentation } from "./page_presentation.js";
import { look_here } from "./look_here.js";
import { unsaved } from "./unsaved.js";
import { downloading, dragged } from "./downloading.js";
import { uploading } from "./uploading.js";
/** @import { Field } from "../ui/field.js" */
/** @import { GivenFiles } from "../window/transfer.js" */
/** @import { Given } from "../window/selections.js" */
/** @import { Picture } from "../ui/markup.js" */
/** @import { Thing } from "./thing.js" */
/** @import { Seen } from "./seen.js" */
/** @import { Own, Program } from "./thing_window.js" */
/** @import { Around, Way } from "./way.js" */
/** @import { Match, Row, Search } from "./search.js" */
/** @import { Ask, Source } from "./sources.js" */
/** @import { TextColors } from "./text_colors.js" */
/** @import { TextHelping } from "./text_helping.js" */
/** @import { Part, Result } from "../results.js" */

/** How large thumbnails are (device pixels), and how many windows there are at most where only one is seen at a time. */
const SMALL = 320, MOST_HIDDEN = 8;
/** How long after typing it's kept (ms). */
const KEEP_MS = 300;

/** look: the person's look.json. begins: the address of what the page shows if its own says nothing. name: what the outermost folder is called. can_change: this device can change files; can_arrange: also add, move and remove them. has_models: the computer draws 3D models. @type {{ look: string | null, begins: string, name: string, can_change: boolean, can_arrange: boolean, has_models: boolean }} */
const first = JSON.parse(document.querySelector('head > script[type="application/json"]')?.textContent ?? "{}");

/** Where the computer gives out the folder that is shared, what does things with its files, and what was moved to the trash from here (lua/everything/web_page.lua). */
const SHARED = "shared", REMOTE_FILES = "files", REMOVED = "removed";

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

// On a desktop, whether anything is blurred is also up to the desktop, which a page doesn't know. So it only blurs if look.json says so.
const look = looking.new({ ...shipped.look, all: { ...shipped.look.all, blur: false } });
let computer = looking.empty();
if (first.look) try {
	/** @type {string[]} */
	const faults = [];
	computer = looking.read(first.look, faults);
	if (faults.length > 0) console.warn(`Ignored in look.json: ${faults.join("; ")}`);
} catch (error) {
	console.warn("Can't read look.json, so the usual appearance is shown.", error);
}
// All browsers can.
look.blurs(true);
const is_dark = matchMedia("(prefers-color-scheme: dark)");
look.by_desktop(is_dark.matches);
is_dark.addEventListener("change", () => {
	look.by_desktop(is_dark.matches);
	dress();
});
const { seen } = look;
const here = look_here({ look, computer, share: first.name, changed: dress });

// These keys are the browser's: its zoom also enlarges the menus, and it reloads the page.
const bound = bindings.bind(shipped.bindings, new Map(["larger", "smaller", "reset_zoom", "reload"].map((id) => [id, []])));
// What isn't there in a page yet, and what this device isn't allowed to do.
const WITHOUT = ["quit", "edit_look",
	...(first.can_change ? [] : ["save", "edit", "crop"]), ...(first.can_arrange ? [] : ["take", "put", "upload", "save_copy", "save_without_metadata"])];
const people = new Map([...shipped.people].filter(([id, one]) => (first.can_change || !one.of_interface) && !WITHOUT.includes(id)));

/** @param {string} at */
const link_to = (at) => `?${encodeURI(at)}`;
const wanted = () => location.search ? decodeURIComponent(location.search.slice(1)) : first.begins;

// Windows ------------------------------------------------------------------------------------------------------------

/** By what the window is called for the presentation. What it shows can be moved, so its address is only known from itself. @type {Map<string, Own>} */
const windows = new Map();
let count = 0;
/** @param {string} at @returns {[string, Own] | []} */
const window_at = (at) => [...windows].find(([, own]) => own.thing.at === at) ?? [];
/** What each had, with those that are gone, by the address of the thing. @type {Map<string, json.Json>} */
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
const not_saved = unsaved(first.name);
/** The fields that somebody has typed in, by their names. @type {Map<Own, Map<string, Field>>} */
const typed = new Map();
let is_told = false;
/** @param {Own} own */
function keep(own) {
	const { at } = own.thing, out = own.out(), fields = typed.get(own);
	kept.set(at, out);
	if (!fields) return;
	if (!own.is_unsaved()) {
		typed.delete(own);
		return not_saved.drop(at);
	}
	if (not_saved.keep(at, out, new Map([...fields].map(([name, field]) => [name, field.on.text]))) || is_told) return;
	is_told = true;
	own.say("This browser can't keep unsaved changes. Save them before you close the page.");
}
function save() {
	for (const own of windows.values()) keep(own);
	/** @type {json.Json} */
	const value = { is: "object", fields: new Map([["open", { is: "list", items: [...windows.values()].map(({ thing }) => thing.at) }], ["kept", { is: "object", fields: kept }]]) };
	sessionStorage.setItem(STORED, json.write(value));
}
addEventListener("pagehide", save);

/** @param {string} at */
const name_of = (at) => window_at(at)[1]?.thing.name ?? thing.place_of(at)[1] ?? first.name;
/** @param {string} at */
const is_removed = (at) => at.startsWith(`${REMOVED}/`);
/**
 * The folders that it's in, the outermost first.
 * @param {string} at
 */
function above(at) {
	/** @type {{ name: string, to: string }[]} */
	const out = [];
	if (is_removed(at)) return out;
	for (let [place] = thing.place_of(at); place !== undefined; [place] = thing.place_of(place)) out.unshift({ name: name_of(place), to: link_to(place) });
	return out;
}

const shown = presentation({
	log: console.warn, bindings: bound,
	activated(id) {
		dress();
		if (id === undefined) return go(first.begins);
		// The active one is the last in what is kept.
		const own = windows.get(id);
		if (!own) return;
		windows.delete(id);
		windows.set(id, own);
		const { at, name } = own.thing;
		document.title = name;
		if (at !== wanted()) history.replaceState(null, "", link_to(at));
	},
});
/** What is behind the windows, and what a page of one is on. A look can be transparent, for the desktop behind a window; here it's this. */
function dress() {
	const { style } = document.documentElement;
	style.background = looks.hex(0xff000000 + seen(undefined, undefined).colors.fill % 2 ** 24);
	style.colorScheme = look.is_dark() ? "dark" : "light";
}

/** @type {Way[]} */
const ways = [];
const usage = usages.new(new Map(), () => {});

const smalls = smalls_of({ now_ms, wake, reach, types, ways, side: () => SMALL, most_bytes: 0, follow,
	// Where a link leads isn't known here, so it has no thumbnail of that.
	target_of: (at) => at,
	// The computer draws a model's preview with its own settings; a change there isn't heard of here.
	looked: () => "", follow_look: () => () => {} });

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

/** Those that show what is at that address. @param {string} at */
function looked(at) {
	for (const { thing, looked } of windows.values()) if (thing.at === at) looked();
}
const doing = doings.new({
	reach, types, files: files_there(reach, REMOTE_FILES, REMOVED), is_wanted: (name) => people.get(name)?.of_interface === true, changed: looked,
	moved(from, to, name) {
		/** The new address of something that was at `at`. @param {string} at */
		const after = (at) => at === from ? to : at.startsWith(`${from}/`) ? to + at.slice(from.length) : undefined;
		for (const at of [...kept.keys()]) {
			const now = after(at), out = kept.get(at);
			if (now === undefined || out === undefined) continue;
			kept.delete(at);
			kept.set(now, out);
			not_saved.move(at, now);
		}
		here.moved(after);
		const [from_folder, old] = thing.place_of(from), [to_folder] = thing.place_of(to);
		for (const own of windows.values()) {
			const { at, name: own_name } = own.thing, now = after(at);
			if (now !== undefined) own.moved(now, at === from ? name : own_name);
			if (at === from_folder && at === to_folder && old !== undefined) own.renamed(old, name);
		}
		const own = windows.get(shown.active() ?? "");
		if (own && own.thing.at !== wanted()) {
			document.title = own.thing.name;
			history.replaceState(null, "", link_to(own.thing.at));
		}
		save();
	},
	another(at) {
		looked(at);
		const [folder_at] = thing.place_of(at);
		if (folder_at !== undefined) looked(folder_at);
	},
});
const pasted = pasting.new({
	reach, types, work: doing, key: (at) => at, cancel_key: () => bindings.shown(bound, "cancel"), busy() {}, log: console.warn, wake, now_ms,
	own_folder: (told) => told(SHARED, ""), open: (at, _, told) => open(at, told),
});
const uploads = uploading({ reach, doing, now_ms });
const downloads = downloading({ types, file_of, now_ms });
/**
 * @param {Given & Partial<GivenFiles>} given
 * @param {Thing | undefined} folder
 * @param {Own | undefined} from
 */
function take(given, folder, from) {
	// Beside a file whose window it is.
	const folder_at = folder?.seen, near = folder_at ?? (from && thing.place_of(from.thing.at)[0]) ?? SHARED;
	if (given.types.has(handed.OWN)) given.read(handed.OWN, (text) => { if (text !== undefined) pasted.put(text, folder_at, from); });
	else if (given.files && given.files.length > 0 && from) uploads.add(given.files, near, from);
	else selections.read_text(given, (text) => {
		if (!text) return;
		const now = new Date(), two = (/** @type {number} */ n) => String(n).padStart(2, "0");
		const stamp = `${now.getFullYear()}-${two(now.getMonth() + 1)}-${two(now.getDate())} ${[now.getHours(), now.getMinutes(), now.getSeconds()].map(two).join(".")}`;
		pasted.add(`Text ${stamp}.txt`, text, folder_at, from, undefined, undefined, undefined);
	});
}
/** @param {Parameters<NonNullable<Program["confirm"]>>[0]} asked */
function ask_first({ question, about, yes, run }) {
	const text = typeof about === "string" ? about : about();
	if (confirm([question, ...text ? [text] : [], `“OK” means “${yes}”.`].join("\n\n"))) run();
}
/** @type {Program} */
const program = {
	reach, types, ways, people, bindings: bound, follow, look: { ...look, ...here, again_from: () => undefined },
	link_to: ({ at }) => link_to(at), applied: () => undefined, path_of: () => undefined, says_of: (at) => is_removed(at) ? "In the trash" : undefined, file_with: () => undefined, files_at: () => undefined, indexing_of: () => undefined, confirm: ask_first,
	clock, written, cut: pasted.cut, move: pasted.move, stop_copying: (own) => uploads.stop(own) || downloads.stop(own) || pasted.stop_copying(own),
	add: (name, content, folder_at, own, said) => pasted.add(name, content, folder_at, own, undefined, said, undefined), kept_at_once: keep,
	edited(own, name, _how, _edit, field) {
		const fields = typed.get(own) ?? new Map();
		fields.set(name, field);
		typed.set(own, fields);
		wake(save, now_ms() + KEEP_MS);
	},
	texts: (at) => not_saved.find(at)?.texts ?? new Map(), adopt() {}, open_look() {}, open_as() {}, buttons: { signs: shipped.signs, most: shipped.most_buttons, changes: shipped.changes, offers: shipped.offers, groups: shipped.groups, keeps_more: true }, first_slots: shipped.slots, layout: arounds.nothing,
	doing,
	small: smalls.small, small_again: smalls.again, usage, slots: slots.new({ is_apart: (id) => people.get(id)?.is_apart === true, count: 8, usage, state: new Map(), changed() {} }), windows: shown.own, person_of, now_ms, log: console.warn, save,
	open: ({ at }) => go(at), find: (from) => find(from),
	go_to_symbol(from) {
		const field = from.text(), list = field && symbols.listed(field, (place) => field.show_place(place));
		return list && (() => find(from, undefined, list));
	},
	pick_folder: (from, got) => find(from, got), folders: () => [...windows.values()].filter((own) => own.folder()).length, asked: undefined, download: downloads.add, take,
	offer: (things, verb) => handed.offer(things, verb, dragged(types, things)),
	takes: ({ types }) => !first.can_arrange ? undefined : types.has(handed.OWN) ? handed.OWN : types.has(FILES) ? FILES : selections.text_type(types),
	gone(own) {
		keep(own);
		typed.delete(own);
		for (const [id, one] of windows) if (one === own) windows.delete(id);
		save();
		return true;
	},
	quit() {}, left() {}, restored() {}, came_forward() {},
};

/** @type {Search | undefined} */
let search;
/** @type {ReturnType<typeof finders.open>[0]} */
let finder;
/**
 * @param {Own | undefined} from
 * @param {(at: string | undefined) => void} [got] a folder is wanted
 * @param {Parameters<typeof finders.open>[0]["list"]} [list] only what is in it
 */
function find(from, got, list) {
	finder?.close();
	/** @param {string} at */
	const known = (at) => ({ at, name: name_of(at), is_folder: at === SHARED || window_at(at)[1]?.folder() !== undefined, note: above(at).map(({ name }) => name).join(" / ") });
	/**
	 * @param {ReturnType<typeof known>} one
	 * @param {boolean} is_first
	 */
	const item_of = (one, is_first) => ({ is_first, key: one.at, label: one.name, note: one.note, small: () => small_of(one.at), run: () => got ? got(one.at) : go(one.at) });
	/**
	 * @param {string} id
	 * @param {Ask} ask
	 * @returns {Source}
	 */
	const always = (id, ask) => ({ id, label: shipped.sources.get(id)?.label ?? id, scope: shipped.sources.get(id)?.scope ?? [], asked: "always", is_at_once: id !== "files", open: () => [{ ask }, undefined] });
	/** As everything.program has them on the computer. @type {Source[]} */
	const searched = [];
	if (!got) searched.push(always("actions", (typed, add, ended) => {
		const all = [...from?.actions() ?? [], ...here.has_any() ? [{ key: "do reset_look", label: "Reset the appearance in this browser", words: "look colors dark light opacity sort default", note: "", run: here.reset }] : []];
		add(all.filter((one) => finders.begins(`${one.label} ${one.words ?? ""}`, typed)).map((one) => {
			if (typed === "") one.is_first = !one.is_last; else one.is_last = undefined;
			return { item: one };
		}));
		ended();
		return undefined;
	}));
	if (!got) searched.push(always("windows", (typed, add, ended) => {
		if (/\S/.test(typed)) add([...windows.values()].reverse().filter((own) => own !== from && finders.matches(own.thing.name, typed)).map((own) => {
			const { at, name } = own.thing, { note } = known(at);
			return { item: { key: at, label: name, note: `${note && `${note} · `}Open window${own.is_unsaved() ? " · Unsaved" : ""}`, run: () => go(at) } };
		}));
		ended();
		return undefined;
	}));
	searched.push(always("recent", (typed, add, ended) => {
		const all = [...new Set([...kept.keys(), ...[...windows.values()].map((own) => own.thing.at)])].reverse().map(known);
		const out = all.filter((one) => finders.matches(one.name, typed) && (one.is_folder || !got)).map((one) => ({ item: item_of(one, typed === "") }));
		const home = known(first.begins);
		if (finders.begins(home.name, typed)) out.push({ item: item_of(home, typed === "") });
		add(out);
		ended();
		return undefined;
	}));
	// Once somebody has asked for contents, all searches until this closes include them.
	let reads_all = false;
	searched.push(always("files", (typed, add, ended, again) => {
		if (!/\S/.test(typed)) {
			ended();
			return undefined;
		}
		return looked_for(typed, (found) => add(found.filter((one) => one.is_folder || !got).map((one) => ({ item: item_of({ at: one.at, name: one.name, is_folder: one.is_folder, note: one.line ?? one.places.join(" / ") }, false), fit: one.rank >= 4 ? one.rank : undefined }))), (is_left_out) => {
			if (is_left_out && !got) add([{ item: { is_offer: true, stays: true, key: "contents", label: `Search file contents for “${typed.trim()}”`, note: "", run() {
				reads_all = true;
				again();
			} } }]);
			ended();
		}, got ? "names" : reads_all ? "all" : "indexed");
	}));
	if (!got) for (const id of search?.sources ?? []) searched.push({ ...always(id, () => undefined), is_at_once: false, open: ({ copy }) => [{ ask: (words, add, ended) => asked_of(id, words, copy, add, ended) }, undefined] });
	const [mine, why] = finders.open({
		list, show: shown.own.open_palette, wants: got ? "folder" : "all", words: "", sources: searched,
		open: go, picked: (at) => got?.(at), small: small_of,
		seen: () => seen(undefined, undefined), blank, now_ms, wake, takes: () => undefined, take() {}, closed: () => { if (finder === mine) finder = undefined; },
	});
	if (!mine) console.warn(why);
	finder = mine;
}
/** @param {string} at */
function small_of(at) {
	const small = smalls.small_at(at);
	return small && { picture: small.picture, text: small.text };
}
/**
 * As everything.looking does on the computer.
 * @param {string} words
 * @param {(found: Match[]) => void} add
 * @param {(is_left_out: boolean) => void} ended whether there are contents that "all" would search besides
 * @param {string} reads
 */
function looked_for(words, add, ended, reads) {
	let running = { stop() {} };
	/** @param {Result<Part<Match>>} result */
	function hear(result) {
		if (result.is !== "done") return ended(false);
		const { items, list_more, losses } = result.value;
		add(items);
		if (list_more) running = list_more(hear);
		else ended(losses.some(({ what }) => what === "contents"));
	}
	if (search) running = search.find({ words, reads }, hear);
	else ended(false);
	return { stop: () => running.stop() };
}

/**
 * Asks a source of the search window that only the computer has.
 * @param {string} source
 * @param {string} words
 * @param {(text: string) => void} copy
 * @param {Parameters<Ask>[1]} add
 * @param {Parameters<Ask>[2]} ended
 */
function asked_of(source, words, copy, add, ended) {
	// A note is the file it opens, so it and that file among the files are one row: here a file is known by its address.
	if (!search || !/\S/.test(words)) return void ended();
	let running = { stop() {} };
	/** @param {Result<Part<Row>>} result */
	function hear(result) {
		if (result.is !== "done") return ended("why" in result ? result.why : undefined);
		const { items, list_more } = result.value;
		if (items.length > 0) add(items.map(({ key, label, note, is_first, fit, opens, copies }) => ({ fit, item: { key: source === "notes" && opens !== undefined ? opens : key, label, note, is_first: is_first || undefined, small: opens === undefined ? undefined : () => small_of(opens), run() {
			if (opens !== undefined) go(opens);
			else if (copies !== undefined) copy(copies);
		} } })));
		if (list_more) running = list_more(hear);
		else ended();
	}
	running = search.ask({ source, words }, hear);
	return { stop: () => running.stop() };
}

/** Those that are being opened. @type {Set<string>} */
const coming = new Set();
/** So many links are followed one after the other, as they can lead to each other. */
const MOST_LINKS = 10;
/**
 * Where a link leads, or nothing if that isn't in what is shared: the computer doesn't say it then.
 * @param {string} at of the link
 * @param {string} leads_to
 */
function target_of(at, leads_to) {
	let [to] = thing.place_of(at);
	if (leads_to === "") return undefined;
	for (const part of leads_to.split("/")) {
		if (to === undefined) return undefined;
		if (part === "..") [to] = thing.place_of(to);
		else if (part !== "" && part !== ".") to = thing.in_folder(reach, to, part);
	}
	return to;
}
/**
 * Has the window of what is at that address in front, and makes it if there is none.
 * @param {string} at
 * @param {(own: Own | undefined, why: string) => void} [then]
 * @param {number} [links] how many led here
 */
function open(at, then = () => {}, links = 0) {
	const [known, there] = window_at(at);
	if (known !== undefined) {
		shown.activate(known);
		return then(there, "");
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
		then(undefined, why);
	}
	reach.find(at, (found) => {
		if (found.is !== "done") return fail("why" in found ? found.why : "");
		const one = thing.read(types, found.value.type, found.value.value);
		if (!one) return fail("unsupported type.");
		if (one.type === thing.LINK) {
			const leads_to = one.value.get("leads_to"), to = typeof leads_to === "string" ? target_of(at, leads_to) : undefined;
			if (to === undefined) return fail("this link leads to something that isn't shared with this device.");
			if (links >= MOST_LINKS) return fail("this link leads to too many other links.");
			coming.delete(at);
			return open(to, then, links + 1);
		}
		const own_name = one.name || name, id = String(++count);
		shown.name({ id, above: () => above(windows.get(id)?.thing.at ?? at), takes_files: first.can_arrange && thing.part(types, one, "folders.folder.Folder") !== undefined });
		thing_windows.open(program, { at, seen: found.value.at, type: one.type, name: own_name, value: one.value, can: one.can }, kept.get(at) ?? not_saved.find(at)?.out, (own, why) => {
			if (!own) return fail(why);
			coming.delete(at);
			windows.set(id, own);
			// Where only one is seen, the others are there so that going back takes no time.
			if (shown.is_single() && windows.size > MOST_HIDDEN) windows.values().next().value?.close();
			save();
			then(own, "");
		});
	});
}
/** @param {string} at */
function go(at) {
	if (at !== wanted()) history.pushState(null, "", link_to(at));
	open(at);
}
const follow_history = () => open(wanted());

/** @type {Promise<TextColors>} */
const colors = new Promise((resolve) => begin("colors", text_colors_carried.TextColors(carrying), (found) => { if (found.is === "done") resolve(found.value); }));
/** @type {TextColors["read"]} */
function color(what, told) {
	const steps = results.steps();
	colors.then(({ read }) => { if (!steps.is_stopped()) steps.now(read(what, told)); });
	return steps.running;
}
/** For writing/outlines.js, which only asks for all of a text once. @type {NonNullable<Parameters<typeof text>[0]["outliner"]>} */
const outliner = { open: (language, read) => {
	const steps = results.steps();
	return {
		change() {},
		ask(_from, _to, told) {
			colors.then(({ outline }) => {
				if (!steps.is_stopped()) steps.now(outline({ language, around: undefined, text: read(Infinity) ?? "" }, (result) => {
					if (result.is !== "done") return "why" in result ? console.warn(result.why) : undefined;
					const { names, places } = result.value, marks = [];
					for (let i = 0; i + 2 < places.length; i += 3) marks.push({ from_byte: places[i] ?? 0, to_byte: places[i + 1] ?? 0, name: names[(places[i + 2] ?? 0) - 1] ?? "" });
					told(marks, false);
				}));
			});
		},
		close: () => steps.running.stop(),
	};
} };
const known_languages = languages.shipped("", "", ""), outlined = outlines.languages(known_languages);
/** @type {Promise<TextHelping>} */
const helping = new Promise((resolve) => begin("helping", text_helping_carried.TextHelping(carrying), (found) => { if (found.is === "done") resolve(found.value); }));
/** @param {Around} around @param {Field} field */
function help(around, field) {
	const { name } = around.thing, now = () => seen("data", around.at());
	field.help_with({ name, wants: () => now().help, colors: () => now().panel, ask(act) {
		const steps = results.steps();
		helping.then((there) => { if (!steps.is_stopped()) steps.now(act(there)); });
		return steps.running;
	} });
}
begin("search", search_carried.Search(carrying), (found) => { if (found.is === "done") search = found.value; });
begin("tiles", tiles_carried.Tiles(carrying), (tiles) => {
	if (tiles.is !== "done") return void document.body.append("why" in tiles ? tiles.why : "");
	ways.push(folder({ blank }), picture({
		draw: first.can_change ? (wanted) => drawing_tools.new({ ...wanted, style: (size) => /** @type {any} */ ({ size }), palette: shipped.palette }) : undefined,
		opener: opening_pictures({
			tiles: tiles.value, file_of, edits: first.can_change ? new Promise((resolve) => begin("edits", picture_edits_carried.PictureEdits(carrying), (found) => { if (found.is === "done") resolve(found.value); })) : undefined,
			folder_at: (at, told) => reach.find(at, (found) => found.is === "done" ? told(folder_carried.Folder(carrying).read(found.value.value), "") : told(undefined, "why" in found ? found.why : "")),
		}),
		checkers(one, other) {
			const key = `${one} ${other}`, square = '<path d="M0 0h32v32H0zM32 32h32v32H32z"';
			const known = checkers.get(key) ?? { address: address_of(`<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><path fill="${looks.hex(other)}" d="M0 0h64v64H0z"/>${square} fill="${looks.hex(one)}"/></svg>`), w: 64, h: 64 };
			checkers.set(key, known);
			return known;
		},
	}), ...first.has_models ? [model_way.new({ now_ms, opener: opening_models({ file_of, models: new Promise((resolve) => begin("models", model_views_carried.ModelViews(carrying), (found) => { if (found.is === "done") resolve(found.value); })) }) })] : [],
	text({ language: navigator.language, languages: known_languages, outliner, outlined: () => outlined, colorer: { open: (language, _, around) => ({ ask: (text, told) => color({ language, around, text }, told) }) } }, help), unknown());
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
