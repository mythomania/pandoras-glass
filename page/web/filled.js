// lua/picture/filled.lua for a page: all of a picture as one that CSS can repeat or cut into nine parts. A file that the browser has whole is that one itself, so its animation goes on;
// anything else is drawn from tiles, without its animation.
import * as nine_patch from "../picture/nine_patch.js";
import * as steps from "../picture/steps.js";
import { viewer } from "../picture/stepped.js";
import * as changes_of from "../things/changes.js";
/** @import { Opened } from "./pictures.js" */
/** @import { Filled } from "../picture/filled.js" */
/** @typedef {{ x: number, y: number, width: number, height: number }} Part */

/** The most pixels that it has; a larger picture is drawn smaller. Phones give a canvas about 16 million. */
const MOST = 2 ** 23;

/**
 * Calls f now, and again when something that it read there has changed, until it returns true or it's stopped.
 * @param {() => boolean} f
 * @returns {() => void}
 */
function until(f) {
	let is_over = false;
	const reader = changes_of.reader(() => queueMicrotask(go));
	const stop = () => {
		is_over = true;
		changes_of.forget(reader);
	};
	function go() {
		if (is_over) return;
		const [is_done, why] = changes_of.reading(reader, f);
		if (why !== undefined) reportError(why);
		if (is_done || why !== undefined) stop();
	}
	go();
	return stop;
}

/**
 * @param {(told: (opened: Opened | undefined, why: string | undefined) => void) => () => void} open what it gives is closed here
 * @param {{ part: Part | undefined, is_mirrored: boolean, is_named_nine: boolean }} wanted
 * @returns {Filled}
 */
export function filled(open, { part, is_mirrored, is_named_nine }) {
	const changes = new changes_of.Changes();
	/** @type {{ address: string, w: number, h: number } | undefined} */
	let image;
	let is_over = false, made = "", stop = () => {}, close = () => {};
	/** @type {Filled} */
	const own = { changes, width: 1, height: 1, insets: undefined, why: undefined, image() {
		changes.read("");
		return /** @type {any} */ (image);
	}, stop() {
		if (is_over) return;
		is_over = true;
		stop();
		close();
		if (made) URL.revokeObjectURL(made);
	} };
	/** @param {string} why */
	const failed = (why) => {
		own.why = why;
		changes.wrote("");
	};
	/** @param {Part} seen @param {(context: OffscreenCanvasRenderingContext2D, by: number) => void} draw in the picture's own pixels */
	async function compose(seen, draw) {
		const by = is_named_nine ? 1 : Math.min(1, Math.sqrt(MOST / (is_mirrored ? 4 : 1) / (seen.width * seen.height)));
		let w = Math.max(1, Math.round(seen.width * by)), h = Math.max(1, Math.round(seen.height * by));
		let canvas = new OffscreenCanvas(w, h), context = canvas.getContext("2d", { willReadFrequently: is_named_nine });
		if (!context) return failed("The browser can't draw the picture.");
		context.scale(w / seen.width, h / seen.height);
		context.translate(-seen.x, -seen.y);
		draw(context, by);
		own.width = seen.width;
		own.height = seen.height;
		if (is_named_nine) {
			const { data } = context.getImageData(0, 0, w, h);
			const insets = nine_patch.insets((x, y) => {
				const at = (y * w + x) * 4;
				return data[at + 3] === 255 && !data[at] && !data[at + 1] && !data[at + 2];
			}, w, h);
			if (insets) {
				const inner = new OffscreenCanvas(w - 2, h - 2);
				inner.getContext("2d")?.drawImage(canvas, -1, -1);
				canvas = inner;
				w -= 2;
				h -= 2;
				own.insets = insets;
				own.width = w;
				own.height = h;
			}
		}
		if (is_mirrored) {
			const four = new OffscreenCanvas(2 * w, 2 * h), on = four.getContext("2d");
			for (const [x, y] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) {
				on?.setTransform(x ?? 1, 0, 0, y ?? 1, x === 1 ? 0 : 2 * w, y === 1 ? 0 : 2 * h);
				on?.drawImage(canvas, 0, 0);
			}
			canvas = four;
		}
		const content = await canvas.convertToBlob();
		if (is_over) return;
		made = URL.createObjectURL(content);
		image = { address: made, w: canvas.width, h: canvas.height };
		changes.wrote("");
	}
	const cancel = open((opened, why) => {
		if (is_over) return opened?.close();
		if (!opened) return failed(why ?? "Can't read the picture.");
		close = opened.close;
		const { width, height, picture, stepped } = opened, seen = part ?? { x: 0, y: 0, width, height };
		if (picture) {
			if (!part && !is_mirrored && !is_named_nine) {
				image = picture;
				own.width = width;
				own.height = height;
				return changes.wrote("");
			}
			const whole = new Image();
			whole.src = picture.address;
			whole.decode().then(() => is_over ? undefined : compose(seen, (context) => context.drawImage(whole, 0, 0, width, height))).catch((/** @type {unknown} */ trouble) => failed(String(trouble)));
			return;
		}
		if (!stepped) return failed("Can't read the picture.");
		const eye = viewer({ of: stepped, share: () => 1, is_far: true });
		const by = is_named_nine ? 1 : Math.min(1, Math.sqrt(MOST / (is_mirrored ? 4 : 1) / (seen.width * seen.height)));
		const end = until(() => {
			stepped.changes.read("");
			const [pieces, is_all] = eye.look({ x: seen.x, y: seen.y, w: seen.width, h: seen.height }, by, 0, false);
			if (!is_all) {
				const trouble = stepped.why();
				if (trouble !== undefined) failed(trouble);
				return trouble !== undefined;
			}
			Promise.all(pieces.map(async ({ tile, image: address }) => {
				const one = new Image();
				one.src = address;
				await one.decode();
				return { one, at: steps.place(width, height, tile) };
			})).then((all) => {
				eye.stop();
				return is_over ? undefined : compose(seen, (context) => { for (const { one, at } of all) context.drawImage(one, at.x, at.y, at.w, at.h); });
			}).catch((/** @type {unknown} */ trouble) => failed(String(trouble)));
			return true;
		});
		const before = stop;
		stop = () => {
			before();
			end();
			eye.stop();
		};
	});
	const others = stop;
	stop = () => {
		others();
		cancel();
	};
	return own;
}
