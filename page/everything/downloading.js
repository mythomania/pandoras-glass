// Gives files of the computer to this device: as downloads, and as what a browser needs to drag one out to another program.
//
//   downloading({ types, file_of, now_ms }) -> { add, stop }
//     add(things, from): downloads those that are files. from: the window that says how far it is
//     stop(from) -> whether something was being downloaded from that window
//   dragged(types, things) -> the "DownloadURL" of what is dragged, which Chromium has, and downloads once it's dropped; undefined unless it's one file that can be read at once.
//     Other browsers have nothing like it.
import * as thing from "./thing.js";
import { address_there } from "../web/asking.js";
import { bytes_of } from "../web/bytes.js";
/** @import { Running } from "../results.js" */
/** @import { Type } from "../web/described.js" */
/** @import { Own } from "./thing_window.js" */
/** @import { Thing } from "./thing.js" */
/** @typedef {import("../files/file.js").File} File */

/** Bytes. The computer doesn't give more than the last of them at once (lua/files/file.lua's MOST_AT_ONCE). */
const PIECE = 4 * 1024 * 1024, MOST_AT_ONCE = 2 ** 28;
/** How often it's said how far it is, and after which time at first (ms). */
const PROGRESS_MS = 500;
/** For so long the browser may take to begin with a download (ms). */
const BEGINS_MS = 60000;
const KIND = "files.file.File", TYPE = "application/octet-stream";

/** @param {Map<string, Type>} types @param {Thing[]} things */
export function dragged(types, things) {
	const [one] = things, part = one && things.length === 1 ? thing.part(types, one, KIND) : undefined, size = part?.value.get("size_bytes");
	if (!one || !part || typeof size !== "number" || size > MOST_AT_ONCE) return undefined;
	// The first two colons separate its parts.
	return `${TYPE}:${one.name.replaceAll(":", "_")}:${new URL(address_there(part.at, "read"), document.baseURI).href}`;
}

/** @param {{ types: Map<string, Type>, file_of: (part: Thing) => File, now_ms: () => number }} o */
export function downloading({ types, file_of, now_ms }) {
	/** @type {Map<Own, { stop: () => void }>} */
	const running = new Map();

	/** @param {Thing[]} things @param {Own} from */
	async function add(things, from) {
		let is_stopped = false, done = 0, said = now_ms();
		/** @type {() => void} */
		let stop_reading = () => {};
		running.get(from)?.stop();
		const state = { stop() {
			is_stopped = true;
			stop_reading();
		} };
		running.set(from, state);
		const all = things.flatMap((one) => {
			const part = thing.part(types, one, KIND);
			return part ? [{ name: one.name, file: file_of(part) }] : [];
		});
		const total = all.reduce((sum, { file }) => sum + (file.size_bytes ?? 0), 0), what = all.length === 1 ? `“${all[0]?.name}”` : `${all.length} files`;
		try {
			for (const { name, file } of all) {
				// The browser keeps large ones on the disk.
				/** @type {Blob[]} */
				const pieces = [];
				for (let at = 0, count = PIECE; count === PIECE; at += count) {
					const piece = bytes_of(await new Promise((/** @type {(piece: string) => void} */ resolve, reject) => {
						/** @type {Running} */
						const reading = file.read_part({ from_byte: at, count_bytes: PIECE }, (read) => read.is === "done" ? resolve(read.value) : reject(new Error("why" in read ? read.why : "Downloading was stopped.")));
						stop_reading = () => reading.stop();
					}));
					if (is_stopped) throw new Error("Downloading was stopped.");
					count = piece.length;
					pieces.push(new Blob([piece]));
					done += count;
					if (now_ms() - said < PROGRESS_MS) continue;
					said = now_ms();
					from.say(`Downloading ${what}${total > 0 ? `: ${Math.min(100, Math.floor(100 * done / total))} %` : ""}. To stop, press Esc.`);
				}
				const link = document.createElement("a"), address = URL.createObjectURL(new Blob(pieces, { type: TYPE }));
				link.href = address;
				link.download = name;
				link.click();
				setTimeout(() => URL.revokeObjectURL(address), BEGINS_MS);
			}
			from.say(`Downloaded ${what}`);
		} catch (error) {
			if (running.get(from) === state) from.say(error instanceof Error ? error.message : String(error));
		}
		if (running.get(from) === state) running.delete(from);
	}
	return {
		add: (/** @type {Thing[]} */ things, /** @type {Own} */ from) => void add(things, from).catch(reportError),
		/** @param {Own} from */
		stop(from) {
			const own = running.get(from);
			own?.stop();
			return own !== undefined;
		},
	};
}
