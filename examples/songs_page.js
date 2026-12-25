// The songs of examples/run.lua in a page on another device: the same as in its windows, over the line (docs/javascript.md, section
// 4). It lies beside what page/build makes. Its address says whose page it is and which window of that device's; what is open
// in it is kept on the computer.
import stand_ins from "./handed.js";
import stamp from "./stamp.js";
import * as keeping from "./ui/kept.js";
import * as looks from "./example/song_looks.js";
import song_page from "./example/song_page.js";
import { View } from "./example/song_view.js";
import { live } from "./live.js";
import { show } from "./show.js";
import { forget, reader, reading } from "./things/changes.js";

// So long after something has changed, what is open is saved (ms).
const SAVED_AFTER = 300;

const address = new URL(import.meta.url).searchParams;
const place = address.get("place") ?? "", name = address.get("window") ?? "";

/** @type {keeping.Kept | undefined} */
let kept;
const line = live({
	stamp, latest: ["kept.save"],
	say(problem) {
		// Its answer won't come, so nothing has to wait for that.
		if (problem.is === "dropped" || problem.is === "failed") kept?.asking().let_go();
	},
});
const handed = stand_ins(line);

function connection() {
	const state = line.state();
	return state.is === "broken" ? "broken" : state.is !== "stopped" ? "here" : state.why === "not let in" ? state.why : "stopped";
}

/** @type {View | undefined} */
let view;
/** Whether all is here that is seen first. It has read what is missing, so it is told when that comes. */
function is_here() {
	const saved = handed.kept.saved(place, name);
	if (!view) {
		if (saved.is === "waiting") return false;
		kept = keeping.new(saved.open);
		view = new View({
			songs: handed.songs, place, kept, form: saved.form, connection, now_ms: () => performance.now(),
			// A window of its own, which nobody has had before.
			again: () => open(crypto.getRandomValues(new Uint32Array(1))[0]?.toString(16).padStart(8, "0")),
		});
	}
	const text = view.text();
	return typeof handed.songs.count(text) === "number" && handed.songs.part(text, 1).is === "here" && handed.songs.says(place).is === "here";
}

const starting = reader(() => queueMicrotask(start));
function start() {
	const [is_ready, why] = reading(starting, is_here);
	if (why) throw new Error(why);
	// The page can be read, but nothing in it works, so it says why.
	const status = document.querySelector("[role=status]");
	if (!is_ready || !view || !kept) {
		const [is] = reading(watching, connection);
		if (status) status.textContent = is === "here" ? "" : "No connection. Nothing works here until there is one.";
		return;
	}
	forget(starting);
	forget(watching);
	run(view, kept);
}
const watching = reader(() => queueMicrotask(start));

/** @param {string} look */
function sheet(look) {
	const link = document.querySelector(`link[href="${look}.css"]`);
	if (link instanceof HTMLLinkElement) return link;
	return document.head.appendChild(Object.assign(document.createElement("link"), { rel: "stylesheet", media: "not all", href: `${look}.css` }));
}

/**
 * @param {View} view
 * @param {keeping.Kept} kept
 */
function run(view, kept) {
	const page = song_page(view);
	/** @type {ReturnType<typeof setTimeout> | undefined} */
	let timer;
	let saved = "";
	function save() {
		clearTimeout(timer);
		timer = undefined;
		keep();
		const out = kept.out(), form = view.form();
		const text = JSON.stringify([form, out], (_, value) => value instanceof Map ? [...value] : value);
		if (text === saved) return;
		saved = text;
		handed.kept.save(place, name, form, out);
	}
	const keep = show({
		kept,
		page: () => page(view.form() === "tiles" ? looks.tiles : looks.list),
		styles: new Map([[page(looks.list).look, sheet("list")], [page(looks.tiles).look, sheet("tiles")]]),
		noted() {
			timer ??= setTimeout(save, SAVED_AFTER);
		},
	});
	// Firefox has ended the line already when it tells of pagehide. A phone may end a page that nobody sees without another word.
	addEventListener("beforeunload", save);
	addEventListener("pagehide", save);
	document.addEventListener("visibilitychange", () => { if (document.visibilityState === "hidden") save(); });
	// What was asked won't be answered without a line, and what waits for its end mustn't keep the keys from working.
	const broken = reader(() => queueMicrotask(let_go));
	function let_go() {
		const [is] = reading(broken, connection);
		if (is !== "here") kept.asking().let_go();
	}
	let_go();
	Object.assign(globalThis, { view, songs: handed.songs, line });
}
start();
