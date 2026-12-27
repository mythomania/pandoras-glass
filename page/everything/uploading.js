// Adds files of this device to a folder of the computer: small ones at once, larger ones in pieces, and folders with everything in them.
//
//   uploading({ reach, doing, now_ms }) -> { add, stop }
//     add(files, folder_at, from): files: of window/transfer.js. from: the window that says how far it is
//     stop(from) -> whether something was being added from that window
import * as thing from "./thing.js";
import { text_of } from "../web/bytes.js";
/** @import { Doing } from "./doing.js" */
/** @import { Reach } from "../in_page/reach.js" */
/** @import { Own } from "./thing_window.js" */
/** @import { Json } from "../web/json.js" */
/** @import { Came } from "../window/transfer.js" */

/** Bytes. The computer takes 32 MB with a request, and a text can be longer in it than here. */
const AT_ONCE = 1024 * 1024, PIECE = 4 * 1024 * 1024;
/** How often it's said how far it is, and after which time at first (ms). */
const PROGRESS_MS = 500;

/** @param {Record<string, Json>} fields @returns {Json} */
const object = (fields) => ({ is: "object", fields: new Map(Object.entries(fields)) });

/** @param {{ reach: Reach, doing: Doing, now_ms: () => number }} o */
export function uploading({ reach, doing, now_ms }) {
	/** @type {Map<Own, { is_stopped: boolean }>} */
	const running = new Map();

	/**
	 * @param {string} at
	 * @param {string} name
	 * @param {Json | undefined} given
	 * @returns {Promise<Json>}
	 */
	const call = (at, name, given) => new Promise((resolve, reject) => reach.call(at, name, given, (got) => {
		if (got.is === "done") resolve(got.value.value);
		else reject(new Error("why" in got ? got.why : "It was stopped."));
	}));

	/**
	 * @param {Came[]} files
	 * @param {string} folder_at
	 * @param {Own} from
	 */
	function add(files, folder_at, from) {
		const state = { is_stopped: false };
		let done = 0, total = 0, said = now_ms();
		running.set(from, state);
		/** @param {number} bytes */
		function sent(bytes) {
			if (state.is_stopped) throw new Error("Uploading was stopped.");
			done += bytes;
			if (now_ms() - said < PROGRESS_MS) return;
			said = now_ms();
			from.say(`Uploading ${files.length === 1 ? `“${files[0]?.name}”` : `${files.length} items`}: ${Math.floor(100 * done / Math.max(1, total))} %. To stop, press Esc.`);
		}
		/**
		 * @param {string} at
		 * @param {string} name
		 * @param {Came} came
		 */
		async function write(at, name, came) {
			if (came.list) {
				await call(at, "add_folder", name);
				const own_at = thing.in_folder(reach, thing.place(at), name);
				for (const one of await came.list()) {
					total += one.file?.size ?? 0;
					await write(own_at, one.name, one);
				}
				return;
			}
			const { file } = came;
			if (file.size <= AT_ONCE) {
				await call(at, "add_file", object({ name, content: text_of(await file.bytes()) }));
				return sent(file.size);
			}
			const writing = await call(at, "add_file_in_pieces", object({ name, size_bytes: file.size }));
			const own_at = typeof writing === "object" && writing.is === "object" ? writing.fields.get("at") : undefined;
			if (typeof own_at !== "string") throw new Error("The computer answered with something that this page doesn't know.");
			try {
				for (let from = 0; from < file.size; from += PIECE) {
					const piece = file.slice(from, from + PIECE);
					await call(own_at, "write", text_of(await piece.bytes()));
					sent(piece.size);
				}
				await call(own_at, "finish", undefined);
			} catch (error) {
				await call(own_at, "give_up", undefined).catch(() => {});
				throw error;
			}
		}
		for (const { file } of files) total += file?.size ?? 0;
		doing.add_all(files.map((came) => ({
			name: came.name, is_folder: !came.file,
			write: (name, told) => void write(folder_at, name, came).then(() => told(undefined), (error) => told(error instanceof Error ? error.message : String(error))),
		})), folder_at, (change, why) => {
			if (running.get(from) === state) running.delete(from);
			if (!why) from.say("");
			if (change) change.offers_name = true;
			from.did(change, why);
		});
	}
	return {
		add,
		/** @param {Own} from */
		stop(from) {
			const state = running.get(from);
			if (state) state.is_stopped = true;
			return state !== undefined;
		},
	};
}
