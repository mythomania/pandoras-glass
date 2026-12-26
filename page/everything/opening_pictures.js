// Opens pictures for lua/everything/ways/picture.lua in a page: the computer sends what is seen of one, in steps and tiles. lua/everything/opening_pictures.lua is the one for windows.
//
//   opening_pictures({ tiles, file_of }) -> an Opener. tiles: lua/picture/tiles.lua's. file_of(part) -> the File that a Thing is
import * as thing from "./thing.js";
import * as text_files from "./text_files.js";
import { BEGINS } from "./way.js";
import { pictures } from "../web/pictures.js";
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
 * @param {{ tiles: Tiles, file_of: (part: Thing) => File }} o
 * @returns {Opener}
 */
export default function opening_pictures({ tiles, file_of }) {
	const all = pictures(tiles);
	/**
	 * @param {Thing} part
	 * @param {(opened: Opened | undefined, why?: string) => void} told
	 */
	function open(part, told) {
		all.open(file_of(part), (large, why) => {
			if (!large) return told(undefined, why);
			const { width, height, count, has_alpha, close } = large;
			told({
				width, height, count, has_alpha, content: "", is_png: false, grid: undefined, close,
				can_save: () => false,
				// Always all of it, as nothing here crops.
				show: () => ({ large, solid: undefined, stop() {} }),
				again({ reach, types, thing: whole }, is_anew, hear) {
					reach.find(whole.at, (found) => {
						if (found.is !== "done") return hear({ gone: "why" in found ? found.why : "" });
						const one = thing.read(types, found.value.type, found.value.value), now = one && thing.part(types, one, part.type);
						if (!now) return hear({ gone: "The file was replaced by something else." });
						if (now.seen === part.seen && !is_anew) return hear({});
						open(now, (opened, trouble) => hear({ opened, why: trouble }));
					});
				},
				crop: (_, _is_png, _shapes, give) => give(undefined),
			});
		});
	}
	return {
		first: (around, told) => open(around.part, (opened) => told(opened)),
		of_content: (_, told) => told(undefined),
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
