// Opens pictures for lua/everything/ways/picture.lua in a page: the computer sends what is seen of one, in steps and tiles, and changes it (lua/everything/picture_edits.lua).
// lua/everything/opening_pictures.lua is the one for windows.
//
//   opening_pictures({ tiles, file_of, edits, folder_at, side }) -> an Opener. tiles: lua/picture/tiles.lua's. file_of(part) -> the File that a Thing is
//     edits: a promise of the PictureEdits, or undefined if this device can't change anything. folder_at(at, told): told(the Folder at that address), or told(undefined, why)
//     side: where backgrounds are asked for (lua/everything/backgrounds.lua)
import * as thing from "./thing.js";
import * as text_files from "./text_files.js";
import { BEGINS } from "./way.js";
import * as turned from "../picture/turned.js";
import * as backgrounds from "./backgrounds.js";
import * as nine_patch from "../picture/nine_patch.js";
import { bytes_of } from "../web/bytes.js";
import { filled } from "../web/filled.js";
import { part_of, pictures } from "../web/pictures.js";
/** @typedef {ReturnType<ReturnType<typeof import("./picture_edits_carried.js").PictureEdits>["read"]>} PictureEdits */
/** @typedef {ReturnType<ReturnType<typeof import("../folders/folder_carried.js").Folder>["read"]>} Folder */
/** @typedef {ReturnType<ReturnType<typeof import("./picture_edits_carried.js").Look>["read"]>} Look */
/** @import { Around } from "./way.js" */
/** @typedef {{ x: number, y: number, width: number, height: number }} Part */
/** @import { Opener, Opened, Again } from "./ways/picture.js" */
/** @import { Small } from "./way.js" */
/** @import { Thing } from "./thing.js" */
/** @import { Tiles } from "../picture/tiles.js" */
/** @typedef {Parameters<Tiles["look"]>[0]} File */

/** Enough to see whether something is transparent in a thumbnail (pixels). */
const SIDE = 32;

/**
 * Whether one sees through parts of it, so that it isn't a rectangle.
 * @param {HTMLImageElement} image
 */
function is_shaped(image) {
	const context = new OffscreenCanvas(SIDE, SIDE).getContext("2d", { willReadFrequently: true });
	if (!context) return false;
	context.drawImage(image, 0, 0, SIDE, SIDE);
	const { data } = context.getImageData(0, 0, SIDE, SIDE);
	for (let i = 3; i < data.length; i += 4) if ((data[i] ?? 255) < 128) return true;
	return false;
}

/**
 * @param {{ tiles: Tiles, file_of: (part: Thing) => File, edits: Promise<PictureEdits> | undefined, folder_at: (at: string, told: (folder: Folder | undefined, why: string) => void) => void, side: Parameters<typeof backgrounds.file>[0] }} o
 * @returns {Opener}
 */
export default function opening_pictures({ tiles, file_of, edits, folder_at, side }) {
	const all = pictures(tiles);
	/** @param {{ is: string, why?: string }} result */
	const why_of = (result) => result.why ?? "It was stopped.";
	/**
	 * Puts a made picture into a folder.
	 * @param {PictureEdits} own
	 * @param {string} id
	 * @returns {(at: string, name: string, told: (why: string | undefined) => void) => void}
	 */
	const adds = (own, id) => (at, name, told) => folder_at(at, (into, why) => {
		if (!into) return told(why);
		own.add({ id, folder: into, name }, (added) => told(added.is === "done" ? undefined : why_of(added)));
	});
	/**
	 * Puts a made picture where the file is.
	 * @param {PictureEdits} own
	 * @param {string} id
	 * @param {Around} around
	 * @returns {(told: (before: any, why: string) => void) => void}
	 */
	const replaces = (own, id, { reach, types, thing: whole, part }) => (told) => reach.find(whole.at, (found) => {
		// As it is by now, as each save makes another version of it.
		const one = found.is === "done" && thing.read(types, found.value.type, found.value.value), now = one && thing.part(types, one, part.type);
		if (!now) return told(undefined, "The file isn't there anymore.");
		own.replace({ id, file: file_of(now) }, (done) => done.is === "done" ? told(replaces(own, done.value.id, { reach, types, thing: whole, part }), done.value.is_in_trash ? "The original is in the trash." : "") : told(undefined, why_of(done)));
	});
	/**
	 * @param {Around} around
	 * @param {Thing} part
	 * @param {(opened: Opened | undefined, why?: string) => void} told
	 */
	function open(around, part, told) {
		all.open(file_of(part), (large, why) => {
			if (!large) return told(undefined, why);
			const { width, height, count, has_alpha, close } = large;
			/** What the computer can do with it, once that is known. @type {Look | undefined} */
			let look;
			/** @type {Opened} */
			const opened = {
				width, height, count, has_alpha, content: "", is_png: false, grid: undefined, close,
				can_save: () => opened.is_png || (look?.is_jpeg ?? false),
				formats: () => look?.formats ?? [],
				show(area, _, known) {
					if (edits && !look) edits.then((own) => own.look(file_of(part), (result) => {
						if (result.is !== "done" || look) return;
						look = result.value;
						opened.is_png = look.is_png;
						if (look.jpeg) {
							const { way, width: w, height: h, step_x, step_y } = look.jpeg, [x, y] = turned.grid(way, w, h, step_x, step_y);
							opened.grid = { x, y };
						}
						known();
					}));
					return { large: area ? part_of(large, area) : large, solid: undefined, stop() {} };
				},
				fill(area, shapes, mode, is_named_nine) {
					const is_mirrored = mode === "mirrored_tile";
					// Who opened it closes it.
					if (!shapes.length || !edits) return filled((told) => (told({ ...large, close() {} }, undefined), () => {}), { part: area, is_mirrored, is_named_nine });
					// What is drawn on it is drawn by the computer, as for a copy.
					return filled((told) => {
						let is_over = false;
						const failed = (/** @type {string} */ why) => is_over ? undefined : told(undefined, why);
						edits.then((own) => own.make({ file: file_of(part), part: area ?? { x: 0, y: 0, width, height }, is_bare: false, is_png: true, shapes }, (made) => {
							if (made.is !== "done") return failed(why_of(made));
							own.read(made.value.id, (read) => {
								if (read.is !== "done") return failed(why_of(read));
								if (is_over) return;
								const address = URL.createObjectURL(new Blob([bytes_of(read.value)])), w = area?.width ?? width, h = area?.height ?? height;
								told({ width: w, height: h, count: 1, has_alpha, picture: { address, w, h }, stepped: undefined, close: () => URL.revokeObjectURL(address) }, undefined);
							});
						}));
						return () => { is_over = true; };
					}, { part: undefined, is_mirrored, is_named_nine });
				},
				again({ reach, types, thing: whole }, is_anew, hear) {
					reach.find(whole.at, (found) => {
						if (found.is !== "done") return hear({ gone: "why" in found ? found.why : "" });
						const one = thing.read(types, found.value.type, found.value.value), now = one && thing.part(types, one, part.type);
						if (!now) return hear({ gone: "The file was replaced by something else." });
						if (now.seen === part.seen && !is_anew) return hear({});
						open(around, now, (opened, trouble) => hear({ opened, why: trouble }));
					});
				},
				crop(area, as, shapes, give) {
					if (!edits) return give(undefined);
					edits.then((own) => own.make({ file: file_of(part), part: area, is_bare: false, is_png: as?.format === "png", is_jpeg: as?.format === "jpeg", format: as?.format, step: as?.step, most_bytes: as?.most_bytes, number: as?.number, shapes }, (made) => {
						if (made.is !== "done") return give(undefined, made.is === "failed" ? made.why : undefined);
						const { id, is_png: became_png, format, said } = made.value;
						give({ content: adds(own, id), read: (told) => own.read(id, (read) => told(read.is === "done" ? read.value : undefined)), is_png: became_png, format, lost: said, replace: replaces(own, id, around) });
					}));
				},
				without: edits && ((area, shapes, give) => edits.then((own) => own.make({ file: file_of(part), part: area, is_bare: true, is_png: false, shapes }, (made) => {
					if (made.is === "done") give(adds(own, made.value.id), made.value.is_png, made.value.said ?? "");
					else give(undefined, false, why_of(made));
				}))),
			};
			told(opened);
		});
	}
	return {
		first: (around, told) => open(around, around.part, (opened) => told(opened)),
		of_content: (_, told) => told(undefined),
		fill_behind({ file: path, mode }) {
			return filled((told) => {
				let stop = () => {}, is_over = false;
				backgrounds.file(side, path, (file, why) => {
					if (is_over) return;
					if (file) stop = all.open(file, told); else told(undefined, why);
				});
				return () => {
					is_over = true;
					stop();
				};
			}, { part: undefined, is_mirrored: mode === "mirrored_tile", is_named_nine: nine_patch.is_named(path) });
		},
		small(begins, _, _side, told, { part }) {
			// The computer would open each text to find out that it's no picture.
			if (text_files.is_text(text_files.whole_letters(begins, BEGINS)) && !begins.includes("<svg")) return told(undefined);
			all.small(file_of(part), (address) => {
				if (address === undefined) return told(undefined);
				const image = new Image();
				image.src = address;
				image.decode().then(() => told({ picture: { address, w: image.naturalWidth, h: image.naturalHeight }, is_shaped: is_shaped(image) }), () => {
					URL.revokeObjectURL(address);
					told(undefined);
				}).catch(reportError);
			});
		},
	};
}
