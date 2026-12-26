// The song program in a page of its own: with invented songs, and nothing that goes over the network. examples/songs_page.js is the one
// that shows those of a program on the computer.
import * as keeping from "../ui/kept.js";
import * as looks from "./song_looks.js";
import { Handing } from "./song_handing.js";
import song_page from "./song_page.js";
import * as song_view from "./song_view.js";
import * as songs_of from "./songs.js";
import { linked } from "../sheets.js";
import { show } from "../show.js";

// How much the history may take before the oldest steps go, bytes.
const HISTORY = 4e6;

const count = Number(new URLSearchParams(location.search).get("count") ?? 100_000);
const songs = new songs_of.Songs(songs_of.invented(count));
const handing = new Handing({ songs: songs.source(HISTORY) });
const kept = keeping.new();
const view = new song_view.View({
	songs: handing.of("page").songs, kept, form: "list", now_ms: () => performance.now(), again: () => open(location.href),
});
const page = song_page(view);
/** @param {string} name */
const sheet = (name) => {
	const link = document.querySelector(`link[href="${name}.css"]`);
	if (link instanceof HTMLLinkElement) return link;
	return document.head.appendChild(Object.assign(document.createElement("link"), { rel: "stylesheet", media: "not all", href: `${name}.css` }));
};
show({
	kept,
	page: () => page(view.form() === "tiles" ? looks.tiles : looks.list),
	wear: linked(new Map([[page(looks.list).look, sheet("list")], [page(looks.tiles).look, sheet("tiles")]])),
});
Object.assign(globalThis, { songs, view });
