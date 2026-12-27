// Pictures of files far away (lua/picture/tiles.lua) for a page: a small look for a list, and all of one for a plane, as the file itself or in tiles.
import * as steps from "../picture/steps.js";
import * as stepped from "../picture/stepped.js";
import { Changes } from "../things/changes.js";
import { bytes_of } from "./bytes.js";
import { only_old } from "./kept.js";
/** @typedef {Parameters<Tiles["look"]>[0]} File */
/** @import { Tiles } from "../picture/tiles.js" */
/** @import { Stepped } from "../picture/stepped.js" */
/** @import { Picture } from "../ui/markup.js" */
/** @import { Result, Running } from "../results.js" */

/** For the tiles of all pictures: what 96 of them are when they're decoded (bytes). */
const MOST = 96 * 4 * steps.TILE ** 2;
/** What a browser fetches at once from a server without HTTP/2 is 6, and something else may be wanted, too. */
const AT_ONCE = 4;
/** Of an image that is put together from tiles. */
const MOST_PIXELS = 2 ** 24;
const AGAIN_MS = 2000, AGAIN_AT_MOST_MS = 30000;

/** Exactly one of the two: picture: the file itself, as ui/markup.js takes it. stepped: as native.js takes it. close: nobody shows it any more. */
/** @typedef {{ width: number, height: number, count: number, has_alpha: boolean, picture: Picture | undefined, stepped: Stepped<string> | undefined, close: () => void }} Opened */

/** @param {string} content */
const address_of = (content) => URL.createObjectURL(new Blob([bytes_of(content)]));

/**
 * What can't be reached now is tried again, until it's stopped.
 * @template T
 * @param {(told: (result: Result<T>) => void) => Running} call
 * @param {(value: T | undefined, why: string | undefined) => void} told
 * @returns {() => void}
 */
function patiently(call, told) {
	let wait = AGAIN_MS, timer = 0, is_over = false;
	/** @type {Running | undefined} */
	let running;
	const go = () => {
		running = call((result) => {
			if (is_over || result.is === "stopped") return;
			if (result.is === "done") return told(result.value, undefined);
			if (result.is !== "not now") return told(undefined, result.why);
			timer = setTimeout(go, result.again_in_ms ?? wait);
			wait = Math.min(2 * wait, AGAIN_AT_MOST_MS);
		});
	};
	go();
	return () => {
		is_over = true;
		clearTimeout(timer);
		running?.stop();
	};
}

/**
 * The same, but only this part of it is seen (in_page/tiles.lua).
 * @param {Opened} opened
 * @param {{ x: number, y: number, width: number, height: number }} part
 * @returns {Opened}
 */
export function part_of({ width, height, count, has_alpha, picture, stepped: of }, part) {
	/** @type {any} */
	const seen = of ? Object.create(of, { part: { value: part } }) : { width, height, part, address: picture?.address, changes: new Changes() };
	return { width: part.width, height: part.height, count, has_alpha, picture: undefined, stepped: seen, close() {} };
}

/** @param {Tiles} tiles */
export function pictures(tiles) {
	const room = stepped.room(MOST);

	/**
	 * The address of a small look, which is the caller's to revoke. The file itself if it's here already and small: then nothing has to come.
	 * @param {File} file
	 * @param {(address: string | undefined, why: string | undefined) => void} told
	 * @returns {() => void}
	 */
	function small(file, told) {
		let is_over = false, stop = () => {};
		const fetch_it = () => {
			if (!is_over) stop = patiently((hear) => tiles.read_small(file, hear), (content, why) => told(content === undefined ? undefined : address_of(content), why));
		};
		if (file.size_bytes === undefined || file.size_bytes > steps.SMALL) fetch_it();
		else only_old(() => file.read((there) => {
			if (is_over) return;
			if (there.is !== "done") return fetch_it();
			const address = address_of(there.value), image = new Image();
			image.src = address;
			image.decode().then(() => is_over ? URL.revokeObjectURL(address) : told(address, undefined), () => {
				// A browser can't show everything that we can.
				URL.revokeObjectURL(address);
				fetch_it();
			}).catch(reportError);
		}));
		return () => {
			is_over = true;
			stop();
		};
	}

	/**
	 * @param {File} file
	 * @param {(opened: Opened | undefined, why: string | undefined) => void} told
	 * @returns {() => void}
	 */
	function open(file, told) {
		let stop = patiently((hear) => tiles.look(file, hear), (look, why) => {
			if (!look) return told(undefined, why);
			const { width, height, count, has_alpha, is_small } = look;
			if (is_small) {
				stop = patiently((hear) => file.read(hear), (content, trouble) => {
					if (content === undefined) return told(undefined, trouble);
					const address = address_of(content);
					told({ width, height, count, has_alpha, picture: { address, w: width, h: height }, stepped: undefined, close: () => URL.revokeObjectURL(address) }, undefined);
				});
				return;
			}
			const last = steps.last(width, height);
			const of = stepped.new({ room, at_once: AT_ONCE, source: {
				width, height, count, has_alpha,
				get(tile, done) {
					// The one that lists have, too.
					if (tile.step === last && tile.number === 0) return small(file, done);
					return patiently((hear) => tiles.read_tile({ file, tile }, hear), (content, trouble) => done(content === undefined ? undefined : address_of(content), trouble));
				},
				let_go: (address) => URL.revokeObjectURL(address),
				bytes(tile) {
					const { across, down } = steps.place(width, height, tile);
					return across * down * 4;
				},
			} });
			told({ width, height, count, has_alpha, picture: undefined, stepped: of, close: of.stop }, undefined);
		});
		return () => stop();
	}
	/**
	 * One image of it that isn't smaller than it's seen, which is the caller's to revoke: for pictures between text. width: of the original.
	 * @param {File} file
	 * @param {number} wide in device pixels, at most
	 * @param {(found: { address: string, width: number } | undefined, why: string | undefined) => void} told
	 * @returns {() => void}
	 */
	function fitting(file, wide, told) {
		let is_over = false;
		/** @type {(() => void)[]} */
		const stops = [patiently((hear) => tiles.look(file, hear), (look, why) => {
			if (!look) return told(undefined, why);
			const { width, height, is_small } = look, last = steps.last(width, height);
			let step = steps.enough(last, Math.min(1, wide / width), 1);
			while (step < last && steps.size(width, step) * steps.size(height, step) > MOST_PIXELS) step++;
			if (is_small || step === last) {
				stops.push((is_small ? patiently((/** @type {(result: Result<string>) => void} */ hear) => file.read(hear), (content, trouble) => told(content === undefined ? undefined : { address: address_of(content), width }, trouble))
					: small(file, (address, trouble) => told(address === undefined ? undefined : { address, width }, trouble))));
				return;
			}
			const canvas = new OffscreenCanvas(steps.size(width, step), steps.size(height, step)), pen = canvas.getContext("2d"), wanted = steps.in_sight(width, height, step, { x: 0, y: 0, w: width, h: height }, 0);
			let left = wanted.length;
			const next = () => {
				const tile = wanted.pop();
				if (!tile || is_over) return;
				stops.push(patiently((hear) => tiles.read_tile({ file, tile }, hear), async (content, trouble) => {
					if (content === undefined) {
						is_over = true;
						return told(undefined, trouble);
					}
					const bitmap = await createImageBitmap(new Blob([bytes_of(content)]));
					pen?.drawImage(bitmap, tile.column * steps.TILE, tile.row * steps.TILE);
					bitmap.close();
					if (--left > 0) return next();
					const blob = await canvas.convertToBlob();
					if (!is_over) told({ address: URL.createObjectURL(blob), width }, undefined);
				}));
			};
			for (let i = 0; i < AT_ONCE; i++) next();
		})];
		return () => {
			is_over = true;
			for (const stop of stops) stop();
		};
	}
	return { small, open, fitting };
}
