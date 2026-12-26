// Opens models for lua/everything/ways/model.lua in a page: the page has the camera, and the computer sends pictures of what it sees (lua/everything/model_views.lua).
// lua/everything/opening_models.lua is the one for windows.
//
//   opening_models({ models, file_of }) -> an Opener. models: a promise of the ModelViews. file_of(part) -> the File that a Thing is
import { bytes_of } from "../web/bytes.js";
import { GONE } from "./model_views.js";
/** @typedef {ReturnType<ReturnType<typeof import("./model_views_carried.js").ModelViews>["read"]>} ModelViews */
/** @typedef {Parameters<ModelViews["open"]>[0]} File */
/** @import { Opener, Shown } from "./ways/model.js" */
/** @import { Surface } from "../drawn.js" */
/** @import { Thing } from "./thing.js" */

/** For so long nobody has turned it when an exact picture is asked for (ms). */
const RESTS_MS = 200;
/** As lua/everything/drawing_models.lua takes them. */
const LARGEST = 8192, MOST_PIXELS = 2 ** 24;

/** @param {string} content @param {string} type */
const decoded = (content, type) => createImageBitmap(new Blob([bytes_of(content)], { type }), { premultiplyAlpha: "premultiply", colorSpaceConversion: "none" });

/**
 * A JPEG has no alpha, so that is below the colors, as gray.
 * @param {ImageBitmap} both
 */
function joined(both) {
	const w = both.width, h = both.height / 2, canvas = new OffscreenCanvas(w, 2 * h), context = canvas.getContext("2d", { willReadFrequently: true });
	if (!context) return undefined;
	context.drawImage(both, 0, 0);
	const { data } = context.getImageData(0, 0, w, 2 * h), out = new ImageData(w, h), to = out.data, below = 4 * w * h;
	for (let i = 0; i < below; i += 4) {
		// What a JPEG makes of 0 and 255 is close to them.
		const gray = data[below + i] ?? 0, alpha = gray < 6 ? 0 : gray > 249 ? 255 : gray;
		if (alpha === 0) continue;
		const by = 255 / alpha;
		to[i] = (data[i] ?? 0) * by;
		to[i + 1] = (data[i + 1] ?? 0) * by;
		to[i + 2] = (data[i + 2] ?? 0) * by;
		to[i + 3] = alpha;
	}
	return out;
}

/**
 * @param {{ models: Promise<ModelViews>, file_of: (part: Thing) => File }} o
 * @returns {Opener}
 */
export default function opening_models({ models, file_of }) {
	/** @param {{ is: string, why?: string }} result */
	const why_of = (result) => result.why ?? "It was stopped.";
	return {
		open: (around, told) => void models.then((own) => own.open(file_of(around.part), (read) => {
			if (read.is !== "done") return told(undefined, why_of(read));
			let { id } = read.value, is_closed = false;
			/** @type {HTMLCanvasElement | undefined} */
			let node;
			/** @type {ImageData | ImageBitmap | undefined} */
			let last;
			function paint() {
				const context = last && node?.getContext("2d");
				if (!last || !node || !context) return;
				if (node.width !== last.width || node.height !== last.height) [node.width, node.height] = [last.width, last.height];
				if (last instanceof ImageData) return context.putImageData(last, 0, 0);
				context.clearRect(0, 0, node.width, node.height);
				context.drawImage(last, 0, 0);
			}
			// Which picture was asked for last, so that an exact one doesn't replace a newer one.
			let number = 0;
			/** @type {ReturnType<typeof setTimeout> | undefined} */
			let rests;
			/** The computer lets go of models that nobody looks at for a while. @param {(why: string | undefined) => void} then */
			const again = (then) => own.open(file_of(around.part), (read) => {
				if (read.is !== "done") return then(why_of(read));
				({ id } = read.value);
				own.show(id, (shown) => {
					if (shown.is !== "done") return then(why_of(shown));
					await_textures();
					then(undefined);
				});
			});
			/** What `show` gave, and who hears of its changes. @type {Shown | undefined} */
			let now;
			/** @type {(() => void)[]} */
			const hears = [];
			const await_textures = () => own.await_textures(id, (there) => {
				if (there.is !== "done" || is_closed || !now) return;
				now.lacks = there.value.lacks;
				for (const hear of hears) hear();
			});
			/** @type {Shown["draw"]} */
			function draw({ to_screen, eye, light }, width, height, done, is_again = false) {
				const mine = ++number, wanted = { id, to_screen, eye, light: light ?? [], width, height };
				clearTimeout(rests);
				own.draw({ ...wanted, is_exact: false }, async (frame) => {
					if (is_closed) return;
					if (frame.is !== "done") {
						if (why_of(frame) !== GONE || is_again) return done(false, why_of(frame));
						return void again((why) => why === undefined ? draw({ to_screen, eye, light }, width, height, done, true) : done(false, why));
					}
					try {
						const both = await decoded(frame.value, "image/jpeg"), one = joined(both);
						both.close();
						if (one) last = one;
						paint();
					} catch (error) {
						return done(false, error instanceof Error ? error.message : String(error));
					}
					rests = setTimeout(() => own.draw({ ...wanted, id, is_exact: true }, async (exact) => {
						if (exact.is !== "done" || is_closed || mine !== number) return;
						const one = await decoded(exact.value, "image/png");
						if (mine !== number) return one.close();
						last = one;
						paint();
					}), RESTS_MS);
					done(true, undefined);
				});
			}
			/** @type {any} */
			const surface = (/** @type {Surface["is"]} */ is, /** @type {Surface["wants"]} */ wants) => ({
				is,
				put(/** @type {HTMLCanvasElement} */ one) {
					node = one;
					paint();
				},
				wants(/** @type {number} */ w, /** @type {number} */ h) {
					const by = Math.min(1, LARGEST / w, LARGEST / h, Math.sqrt(MOST_PIXELS / (w * h)));
					wants(Math.max(1, Math.floor(w * by)), Math.max(1, Math.floor(h * by)));
				},
			});
			told({
				cameras: read.value.cameras, lacks: read.value.lacks, surface,
				show: (done) => void own.show(id, (shown) => {
					if (shown.is !== "done") return done(undefined, why_of(shown));
					const { least, most, lacks } = shown.value;
					now = { least, most, lacks, draw, changed: (hear) => void hears.push(hear) };
					done(now, undefined);
					await_textures();
				}),
				close() {
					is_closed = true;
					clearTimeout(rests);
					own.close(id, () => {});
				},
			}, undefined);
		})),
		small: (side, told, { part }) => void models.then((own) => own.small({ file: file_of(part), side: Math.max(1, Math.floor(side)) }, (small) => {
			if (small.is !== "done") return told(undefined);
			const address = URL.createObjectURL(new Blob([bytes_of(small.value)], { type: "image/png" })), image = new Image();
			image.src = address;
			image.decode().then(() => told({ picture: { address, w: image.naturalWidth, h: image.naturalHeight }, is_shaped: true }), () => told(undefined));
		})),
	};
}
