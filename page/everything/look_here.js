// What somebody has changed of the appearance in this browser: colors, opacity, and how folders are sorted, filtered and laid out. It's on top of the computer's look.json, which stays as it is, as a
// phone may need something else, and a device that can only read can have it, too. As look.json, but in the browser's storage: what is about single things by share, the rest for all of them.
//
//   look_here({ look, computer, share, changed }) -> the parts of everything.look's Looks that change something, and reset() -> a Step, has_any()
//     look: everything.look_layers' Look. computer: the Layers of look.json. share: what the shared thing is called. changed(): it looks otherwise now
import * as json from "../web/json.js";
import * as layered from "./look_layers.js";
import * as looks from "../ui/looks.js";
/** @import { Layers, Look, Partial } from "./look_layers.js" */
/** @import { Json } from "../web/json.js" */
/** Of everything.look. @typedef {{ back: () => string | undefined, forth: () => string | undefined, kept: (text: string) => Json }} Step */

/** Where a Partial is in Layers. @typedef {{ which: "all" | "types" | "things", name: string }} Place */
/** `as` can also be "system": as the device has it, whatever the computer's look.json says. @typedef {[Step | undefined, string]} Stepped */

const ALL = "look";

/** @param {{ look: Look, computer: Layers, share: string, changed: () => void }} options */
export function look_here({ look, computer, share, changed }) {
	const THINGS = `look ${share}`;
	let mine = layered.empty(), is_told = false;

	/** @param {Layers} layers @param {Place} place */
	const at = (layers, { which, name }) => which === "all" ? layers.all : layers[which].get(name);
	/** @param {Partial | undefined} one */
	function copy_of(one) {
		const out = layered.none();
		layered.lay(out, one);
		return out;
	}
	/** Both together, without what only one of them has being lost. */
	function show() {
		const own = layered.empty();
		for (const from of [computer, mine]) {
			layered.lay(own.all, from.all);
			layered.lay(own.light, from.light);
			layered.lay(own.dark, from.dark);
			for (const which of /** @type {const} */ (["types", "things"])) for (const [name, one] of from[which]) {
				const under = own[which].get(name) ?? layered.none();
				layered.lay(under, one);
				own[which].set(name, under);
			}
		}
		const as = mine.as ?? computer.as;
		look.set({ ...computer, ...own, as: as === "system" ? undefined : as, views: computer.views, schemas: computer.schemas });
		changed();
	}
	function read() {
		mine = layered.empty();
		for (const key of [ALL, THINGS]) try {
			const text = localStorage.getItem(key);
			if (text === null) continue;
			const [value] = json.read(text);
			if (typeof value !== "object" || value.is !== "object") continue;
			const as = value.fields.get("as");
			value.fields.delete("as");
			const { all, types, things } = layered.read(json.write_any(value), []);
			if (key === THINGS) mine.things = things;
			else mine = { ...mine, all, types, as: typeof as === "string" ? as : undefined };
		} catch (error) {
			console.warn("Can't read the appearance that was set here.", error);
		}
	}
	function keep() {
		/** @param {Map<string, Partial>} all @returns {Json} */
		const each = (all) => object([...all].map(([name, one]) => [name, partial_json(one)]));
		try {
			localStorage.setItem(ALL, json.write_any(object([["as", mine.as], ["all", partial_json(mine.all)], ["types", each(mine.types)]])));
			localStorage.setItem(THINGS, json.write_any(object([["things", each(mine.things)]])));
		} catch (error) {
			if (!is_told) console.warn("This browser can't keep the appearance.", error);
			is_told = true;
		}
	}
	/** @param {Place} place @param {Partial} one */
	function put(place, one) {
		if (place.which === "all") mine.all = one;
		else if (partial_json(one).fields.size > 0) mine[place.which].set(place.name, one);
		else mine[place.which].delete(place.name);
	}
	/** @param {() => void} back @param {() => void} forth @returns {Stepped} */
	function step(back, forth) {
		/** @param {() => void} f @returns {() => undefined} */
		const now = (f) => () => {
			f();
			keep();
			show();
		};
		now(forth)();
		// The history of a window doesn't survive the page.
		return [{ back: now(back), forth: now(forth), kept: () => object([]) }, ""];
	}
	/**
	 * @param {Place[]} places
	 * @param {(all: Partial[]) => void} f changes these
	 */
	function change(places, f) {
		const before = places.map((one) => copy_of(at(mine, one))), after = before.map(copy_of);
		f(after);
		/** @param {Partial[]} all */
		const put_all = (all) => places.forEach((place, i) => put(place, copy_of(all[i])));
		return step(() => put_all(before), () => put_all(after));
	}
	/** @param {string | undefined} before @param {string | undefined} after */
	const shade = (before, after) => step(() => { mine.as = before; }, () => { mine.as = after; });
	/** @param {string} key @returns {Place} */
	const thing = (key) => ({ which: "things", name: key });
	/** @type {Place} */
	const EVERYTHING = { which: "all", name: "" };
	/** What a thing has goes to its type, or to everything. @param {string} key @param {Place} to */
	const given_on = (key, to) => change([thing(key), to], (all) => {
		const [one, other] = all;
		if (other) layered.lay(other, one);
		all[0] = layered.none();
	});

	read();
	show();
	addEventListener("storage", ({ key }) => {
		if (key !== ALL && key !== THINGS && key !== null) return;
		read();
		show();
	});
	return {
		/** @param {string} key */
		has_own: (key) => mine.things.has(key),
		said: () => look.own().as,
		/** @param {string | undefined} which */
		by: (which) => shade(mine.as, which ?? (computer.as === undefined ? undefined : "system")),
		/** @param {string} key @param {(one: Partial) => void} f */
		change: (key, f) => change([thing(key)], ([one]) => { if (one) f(one); }),
		/** @param {(one: Partial) => void} f */
		change_all: (f) => change([EVERYTHING], ([one]) => { if (one) f(one); }),
		/** @param {string} type @param {string} key */
		for_type: (type, key) => given_on(key, { which: "types", name: type }),
		/** @param {string} key */
		for_all: (key) => given_on(key, EVERYTHING),
		/** @param {string} key */
		usual: (key) => change([thing(key)], (all) => { all[0] = layered.none(); }),
		/**
		 * As everything.look has it: of the most specific one that says how opaque it is.
		 * @param {string} type
		 * @param {string} key
		 * @param {number} by
		 * @returns {Stepped}
		 */
		clearer(type, key, by) {
			const before = look.seen(type, key).window, next = Math.round(Math.max(0, Math.min(1, before - by)) * 100) / 100;
			if (Math.abs(next - before) < 0.005) return [undefined, by > 0 ? "The window is already fully transparent." : "The window is already opaque."];
			const own = look.own(), place = [thing(key), /** @type {Place} */ ({ which: "types", name: type })].find((one) => at(own, one)?.opacity.has("window")) ?? EVERYTHING;
			return change([place], ([one]) => { for (const name of layered.TOGETHER) one?.opacity.set(name, next); });
		},
		/**
		 * As everything.look has it.
		 * @param {string} type
		 * @param {string} key
		 * @param {string} name
		 * @param {boolean} so
		 */
		set_editor(type, key, name, so) {
			const own = look.own(), place = [thing(key), /** @type {Place} */ ({ which: "types", name: type })].find((one) => at(own, one)?.editor.has(name)) ?? EVERYTHING;
			return change([place], ([one]) => { one?.editor.set(name, so); });
		},
		/**
		 * @param {string} key
		 * @param {string} what "sort", "filter" or "layout"
		 */
		for_folders(key, what) {
			const name = what === "sort" || what === "layout" ? what : "filter", value = look.seen("folder", key)[name];
			/** @type {Place[]} */
			const others = [...mine.things].filter(([, one]) => one[name]).map(([one]) => thing(one));
			return change([{ which: "types", name: "folder" }, ...others], (all) => all.forEach((one, i) => { one[name] = i === 0 ? value : undefined; }));
		},
		/** @param {(at: string) => string | undefined} after the new address of what was moved */
		moved(after) {
			const all = new Map([...mine.things].map(([at, one]) => [after(at) ?? at, one]));
			if ([...all.keys()].every((at) => mine.things.has(at))) return;
			mine.things = all;
			keep();
			show();
		},
		/** As the computer has it again. */
		reset() {
			const before = mine;
			return step(() => { mine = before; }, () => { mine = layered.empty(); });
		},
		has_any: () => mine.as !== undefined || mine.types.size > 0 || mine.things.size > 0 || partial_json(mine.all).fields.size > 0,
	};
}

/** @param {[string, Json | undefined][]} fields @returns {{ is: "object", fields: Map<string, Json> }} */
const object = (fields) => ({ is: "object", fields: new Map(fields.flatMap(([name, one]) => one === undefined ? [] : [[name, one]])) });

/** @param {number[]} items @returns {Json} */
const list = (items) => ({ is: "list", items });

/** As in look.json. @param {Partial} one */
function partial_json({ colors, opacity, contrast, sizes, help, editor, behind, background, picture_mode, insets, blur, through, sort, filter, layout }) {
	/** @param {Map<string, Json> | undefined} all */
	const some = (all) => all && all.size > 0 ? object([...all]) : undefined;
	/** What is empty says something here: no filter, where the type has one. @param {Map<string, Json> | undefined} all */
	const words = (all) => all && object([...all]);
	return object([
		["colors", some(new Map([...colors].map(([name, color]) => [name, looks.hex(color % 2 ** 24 + 0xff000000)])))],
		["opacity", some(opacity)], ["contrast", some(contrast)], ...sizes, ["help", some(help)], ["editor", some(editor)],
		["picture", some(new Map([...(picture_mode ? [/** @type {[string, Json]} */ (["mode", picture_mode])] : []), ...(insets ? [/** @type {[string, Json]} */ (["insets", list(insets)])] : [])]))],
		["behind", background ? object([["file", background.file], ["mode", background.mode], ["scale", background.scale], ["insets", background.insets && list(background.insets)]]) : behind], ["blur", blur], ["through", through], ["sort", words(sort)], ["filter", words(filter)], ["layout", words(layout)],
	]);
}
