// What somebody has typed and not saved, kept in this browser until it's saved or discarded: also if the page is closed, the computer can't be reached, or the file is only opened again another day.
//
//   unsaved(share) -> { keep, drop, find, move }. share: what the shared thing is called, as another link can lead to something else at the same address
//     keep(at, out, texts) -> whether the browser has kept it. out: that of its window. texts: by the names of the fields
//     find(at) -> { out, texts: Map<name, fields.Saved> } | undefined
//     move(at, to): the file is somewhere else now
import * as json from "../web/json.js";
/** @import { Json } from "../web/json.js" */
/** @import { Saved } from "../ui/field.js" */

/** @param {string} share */
export function unsaved(share) {
	/** @param {string} at */
	const key = (at) => `unsaved ${share} ${at}`;
	/**
	 * @param {string} at
	 * @param {Json} out
	 * @param {Map<string, string>} texts
	 */
	function keep(at, out, texts) {
		try {
			localStorage.setItem(key(at), json.write_any({ is: "object", fields: new Map([["out", out], ["texts", { is: "object", fields: new Map(texts) }]]) }));
			return true;
		} catch (error) {
			console.warn("Can't keep what isn't saved.", error);
			return false;
		}
	}
	return {
		keep,
		/** @param {string} at */
		drop: (at) => localStorage.removeItem(key(at)),
		/** @param {string} at @param {string} to */
		move(at, to) {
			const text = localStorage.getItem(key(at));
			if (text === null) return;
			localStorage.setItem(key(to), text);
			localStorage.removeItem(key(at));
		},
		/** @param {string} at @returns {{ out: Json, texts: Map<string, Saved> } | undefined} */
		find(at) {
			try {
				const [value] = json.read(localStorage.getItem(key(at)) ?? "null");
				if (typeof value !== "object" || value.is !== "object") return undefined;
				const out = value.fields.get("out"), given = value.fields.get("texts"), texts = new Map();
				if (out === undefined || typeof given !== "object" || given.is !== "object") return undefined;
				for (const [name, text] of given.fields) if (typeof text === "string") texts.set(name, { content: text, anchor: 0, caret: 0, affinity: "down", done: [], undone: [] });
				return { out, texts };
			} catch (error) {
				console.warn("Can't read what wasn't saved.", error);
				return undefined;
			}
		},
	};
}
