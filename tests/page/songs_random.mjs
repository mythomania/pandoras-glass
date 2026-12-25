// songs_random.mjs <directory with the page> <handed.lua> <first seed> <last seed> [show]: the songs of examples/songs.lua, used by
// two devices with two pages each and by somebody at the computer, all at random, over a network that breaks (simulated.mjs), while the
// program ends and is started again, is killed in the middle of something, or loses its power, waits for another one that writes, or ends a
// device. page and handed.lua: made of example.song_handed.
//
// What is done has to be what a model of it here says. Each change has to end once, one that is done has to be done once, and only the
// last second before the power went may be lost, and always from the end. In the end all is quiet, and all pages show the same songs.
import { resolve } from "node:path";
import { computer, randomly, simulated } from "./simulated.mjs";
const [page, made, first, last, show] = process.argv.slice(2);
const load = (name) => import(resolve(page, name));
const { line } = await load("line.js");
const { default: stand_ins } = await load("handed.js");
const { reader, reading } = await load("things/changes.js");
const keeping = await load("ui/kept.js");
const { View } = await load("example/song_view.js");

const COUNT = 230, PART = 100, SEARCHED = ["", "river", "aa"], LAST_SECOND = 1000;
const totals = { changes: 0, done: 0, refused: 0, unknown: 0, "never sent": 0, lost: 0, "by views": 0, "with sets": 0, "said to be large": 0, connections: 0, stop: 0, cut: 0, kill: 0 };
const text = JSON.stringify;
/** What is chosen, with its fields in the order in which the computer says them. */
const in_order = (given) => given.keys ? { keys: given.keys, ...given.many && { many: { name: given.many.name, count: given.many.count }, but: given.but ?? [] } } : given;

/** What the songs and their undo should do, written from what example/stored_songs.lua and docs/store.md say, and not from how. */
class Model {
	titles = new Map();
	gone = new Set();
	/** By place: steps, each a list of { id, field, before, after }, and those are { value, by }. */
	histories = new Map();
	/** By song and field: the number of the step whose word it is. Taking a step back gives the word back to whom it was from. */
	words = new Map();
	/** What the last step that was taken back or done again changed. */
	changed = [];
	/** What was in each set when it got its name. */
	sets = new Map();
	/** How often something was changed. */
	version = 0;
	history(place) {
		if (!this.histories.has(place)) this.histories.set(place, { done: [], undone: [] });
		return this.histories.get(place);
	}
	word(id, field) { return { value: field === "gone" ? this.gone.has(id) : this.titles.get(id), by: this.words.get(`${id} ${field}`) ?? 0 }; }
	list(searched) { return [...this.titles.keys()].filter((id) => !this.gone.has(id) && this.titles.get(id).toLowerCase().includes(searched.toLowerCase())); }
	/** What is chosen by { keys, many, but }. */
	chosen({ keys, many, but = [] }) { return new Set([...keys, ...(many && this.sets.get(many.name) || []).filter((id) => !but.includes(id))]); }
	set({ id, field }, { value, by }) {
		this.words.set(`${id} ${field}`, by);
		if (field === "title") this.titles.set(id, value);
		else if (value) this.gone.add(id);
		else this.gone.delete(id);
	}
	did(place, changes) {
		const by = ++this.version, step = changes.map(({ id, field, value }) => ({ id, field, before: this.word(id, field), after: { value, by } }));
		for (const one of step) this.set(one, one.after);
		const history = this.history(place);
		history.done.push(step);
		history.undone = [];
	}
	/** Gives how it ended. */
	act(place, what, [a, b]) {
		if (what === "rename") {
			if (!this.titles.has(a) || this.gone.has(a) || !/\S/.test(b)) return "refused";
			if (this.titles.get(a) !== b) this.did(place, [{ id: a, field: "title", value: b }]);
			return "done";
		}
		if (what === "delete") {
			const wanted = this.chosen(b), there = this.list(a).filter((id) => wanted.has(id));
			if (there.length === 0) return "refused";
			this.did(place, there.map((id) => ({ id, field: "gone", value: true })));
			return "done";
		}
		const history = this.history(place), from = a ? history.undone : history.done, to = a ? history.done : history.undone, step = from.pop();
		if (!step) return "refused";
		const [is, will] = a ? ["before", "after"] : ["after", "before"];
		// What is still that step's word. A song that is gone keeps its title.
		const some = step.filter((one) => text(this.word(one.id, one.field)) === text(one[is]) && (one.field === "gone" || !this.gone.has(one.id)));
		if (some.length === 0) return "refused";
		this.version++;
		for (const one of some) this.set(one, one[will]);
		to.push(some);
		this.changed = some.map(({ id }) => id);
		return "done";
	}
}

/**
 * Whether the changes of a page, in order, can be those that the program did for it. ops: { key, how }. did: { key, how, is_lost, is_again }.
 * Those that were lost with the power can have come a second time, as the program couldn't know of them. So can one that was refused before
 * the program was killed: that leaves nothing, so nobody waits until it's noted.
 */
function fits(ops, did) {
	const known = new Map();
	const from = (i, k) => {
		if (i === ops.length) return did.slice(k).every(({ is_lost, is_again }) => is_lost || is_again);
		const at = `${i} ${k}`;
		if (known.has(at)) return known.get(at);
		const { key, how } = ops[i];
		let is_good = (how === "never sent" || how === "unknown") && from(i + 1, k);
		for (let j = k; !is_good && how !== "never sent" && j < did.length; j++) {
			is_good = did[j].key === key && (how === "unknown" || did[j].how === how) && from(i + 1, j + 1);
			if (!did[j].is_lost && !did[j].is_again) break;
		}
		known.set(at, is_good);
		return is_good;
	};
	return from(0, 0);
}

async function run(seed) {
	const random = randomly(seed), program = computer("run_computer.lua", made, "songs_computer.lua"), errors = [], bad = [];
	const expect = (is_good, what) => { if (!is_good) bad.push(what); };
	globalThis.reportError = (error) => errors.push(error);
	let model = new Model(), there, titles = 0;
	/** What there was after each change, by its number. */
	let versions = [], dids = [];
	const revive = (plain) => Object.assign(new Model(), structuredClone(plain));
	const all_did = [], by_wire = new Map();
	const world = simulated({
		random, program,
		said(what, name, rest) {
			if (what === "dump") there = JSON.parse(rest);
			else if (what === "did") {
				const [place, kind, given, how, n] = JSON.parse(rest), one = { place, key: text([kind, given]), how, is_lost: false, is_again: false, at: world.now, name, n };
				all_did.push(one);
				dids.push(one);
				if (by_wire.has(name)) by_wire.get(name).did.push(one);
				world.crossed.push(`${world.now} did ${name} ${rest}`);
				const before = model.version, wanted = model.act(place, kind, given);
				one.is_change = model.version !== before;
				versions.push({ n, model: structuredClone({ ...model }) });
				if (versions.length > 400) versions.splice(0, 200);
				expect(wanted === how, `${text(given)} at ${place} is ${how}, not ${wanted}`);
			} else if (what === "named") model.sets.set(rest, name === "step" ? model.changed : model.list(name.slice(4)));
			else if (what === "ended") {
				world.crossed.push(`${world.now} ended ${name} ${rest}`);
				totals[name]++;
				for (const one of dids) {
					if (name !== "stop") one.is_again = one.how === "refused";
					if (one.n <= Number(rest)) continue;
					one.is_lost = true;
					totals.lost++;
					expect(name === "cut" && one.at >= world.now - LAST_SECOND, `what was done ${world.now - one.at} ms before is lost by ${name}: ${one.key}`);
				}
				dids = dids.filter(({ is_lost }) => !is_lost);
				versions = versions.filter(({ n }) => n <= Number(rest));
				const { sets } = model;
				model = revive(versions.at(-1).model);
				// Names of what is lost are of nothing.
				model.sets = new Map([...sets].filter(([set]) => Number(set.split(" ")[1]) <= Number(rest)));
			} else errors.push(new Error(`${what} ${name} ${rest}`));
		},
	});
	const { at, pick, tell, until, crossed } = world;
	const some = (list) => list[pick(list.length)];

	await tell("dump");
	there.ids.forEach((id, i) => model.titles.set(id, there.titles[i]));
	versions.push({ n: 0, model: structuredClone({ ...model }) });
	const { numbered } = there;

	const pages = [];
	const open = (device, name) => {
		const it = { device, name, ops: [], did: [], problems: [], asked: 0, answered: 0, dropped: 0, shown: undefined, form: undefined, is_open: true };
		const connect = world.connect(device);
		let kept;
		it.line = line({
			stamp: "s1", latest: ["kept.save"], now: () => world.now, later: at, soon: (act) => at(0, act), random, reload: () => false, first: [],
			say(problem) {
				it.problems.push(problem.is);
				if (problem.is === "dropped" || problem.is === "failed") kept?.asking().let_go();
			},
			log: (message) => errors.push(new Error(message)),
			new_id: () => Array.from({ length: 32 }, () => "0123456789abcdef"[pick(16)]).join(""),
			connect(on) {
				const before = world.connections, wire = connect(on);
				by_wire.set(`${before + 1}`, it);
				return wire;
			},
		});
		const handed = stand_ins(it.line);
		/** The same, with all that is changed noted. */
		const noted = (by) => {
			const change = (kind, call) => (...given) => {
				const ended = given.pop(), one = { key: text([kind, given.map(in_order)]), how: undefined, times: 0, by };
				it.ops.push(one);
				call(...given, (how) => {
					one.times++;
					one.how = how.is === "refused" && how.why === "There is no connection right now." ? "never sent" : how.is;
					ended(how);
				});
			};
			const { rename, delete: remove, undo } = handed.songs;
			return { ...handed.songs, rename: change("rename", rename), delete: change("delete", remove), undo: change("undo", undo) };
		};
		it.songs = noted("raw");
		const connection = () => {
			const state = it.line.state();
			return state.is === "broken" ? "broken" : state.is !== "stopped" ? "here" : state.why === "not let in" ? state.why : "stopped";
		};
		kept = keeping.new();
		it.is_large = false;
		it.view = new View({ songs: noted("view"), kept, form: "list", connection, now_ms: () => world.now, again() {} });
		it.kept = kept;
		it.save = () => {
			it.form = pick(2) ? "tiles" : "list";
			handed.kept.save(name, it.form, kept.out());
		};
		const lost = reader(() => at(0, let_go));
		function let_go() {
			if (reading(lost, connection)[0] !== "here") kept.asking().let_go();
		}
		let_go();
		// What it shows, read again whenever something in it is told to be different.
		const part = reader(() => at(0, look));
		function look() {
			if (!it.is_open || !part.changed) return;
			reading(part, () => {
				it.shown = SEARCHED.map((searched) => {
					const count = it.songs.count(searched), songs = [];
					for (let n = 1; typeof count === "number" && n <= Math.ceil(count / PART); n++) {
						const one = it.songs.part(searched, n);
						songs.push(...one.is === "here" ? one.songs : [undefined]);
					}
					return { count, songs };
				});
				it.says = it.songs.says();
				it.rows = [1, 2, 101].map((i) => it.view.source.key_at(i));
				it.count = it.view.source.count();
				// As whoever shows the rows asks for it: which of them are chosen.
				it.marked = new Map();
				for (let i = 1; it.view.text() === "" && i <= Math.min(it.count, PART); i++) {
					const one = it.view.source.key_at(i);
					if (one !== undefined) it.marked.set(one, it.view.choice.has(one));
				}
				it.view.says();
				it.is_large ||= it.view.progress() !== undefined && /^(Deleting|Taking|Doing)/.test(it.view.status());
				it.view.problem();
				return true;
			});
		}
		part.changed = true;
		look();
		pages.push(it);
	};
	open("d1", "");
	open("d1", "2");
	open("d2", "");

	// Few songs, so that all of them get in each other's way.
	const id = () => numbered[pick(random() < 0.8 ? 6 : COUNT)], ids = () => Array.from({ length: 1 + pick(4) }, id);
	const title = () => random() < 0.1 ? some(["", " ", "Aa same"]) : `Aa ${++titles}`;
	const none = () => {};
	const delete_all = (it) => it.songs.all("aa", (chosen) => it.songs.delete(some(["", "aa", "river"]), { ...chosen, keys: [...chosen.keys, ...ids()], ...chosen.many && { but: ids() } }, none));
	const actions = [
		(it) => it.songs.rename(id(), title(), none), (it) => it.songs.rename(id(), title(), none), (it) => it.songs.rename(id(), title(), none),
		(it) => it.songs.delete(some(["", "", "aa"]), { keys: ids() }, none), delete_all, (it) => it.songs.undo(false, none), (it) => it.songs.undo(random() < 0.7, none),
		(it) => it.save(),
		(it) => {
			it.asked++;
			some([(f) => it.songs.all("", f), (f) => it.songs.step("", id(), pick(9) - 4, f), (f) => it.songs.among("aa", ids(), f), (f) => it.songs.took("", f)])(() => { it.answered++; });
		},
		// As a person does it, with the keys that wait.
		({ view }) => { view.choice.only(ids()); view.delete(); },
		({ view }) => view.undo(random() < 0.3),
		({ view }) => {
			view.asked.all((chosen) => view.choice.take(chosen));
			for (const one of ids()) view.asked.turn(() => view.choice.toggle(one));
			view.kept.asking().answer();
			if (random() < 0.15) view.delete();
		},
		// What was taken back is chosen.
		({ view }) => view.delete(),
		({ view }) => {
			const one = id();
			view.choice.only([one]);
			view.open([one]);
			if (!view.renames.keys.has(one)) return;
			view.title(one).on.set_text(title());
			view.close(one, some(["enter", "left", "escape"]));
		},
	];
	const at_computer = [() => `rename window ${id()} ${title()}`, () => `delete window ${ids().join(" ")}`, () => "undo window", () => "redo window"];
	const has_power = random() < 0.5;
	const disturbances = [
		() => world.cut_all(() => random() < 0.5), () => world.cut_all(() => random() < 0.5),
		() => world.no_network(pick(20_000), () => { for (const it of pages) if (random() < 0.5) it.line.again(); }),
		() => tell("stop"), () => tell(has_power ? "stop" : `cut ${pick(8)}`), () => tell(has_power ? "stop" : `cut ${pick(3)}`),
		() => tell(`kill ${1 + pick(4)}`), () => tell(`kill ${1 + pick(4)}`), () => tell(`kill ${1 + pick(4)}`),
		async () => {
			at(pick(5_000), () => tell("release"));
			await tell("hold");
		},
		async () => {
			at(pick(10_000), () => tell("release"));
			await tell("slow");
		},
		async () => {
			at(pick(10_000), () => tell("release"));
			await tell("slow");
		},
	];
	for (let i = 0; i < 150; i++) at(pick(150_000), () => some(actions)(some(pages)));
	// Several at once.
	for (let i = 0; i < 10; i++) at(pick(150_000), () => { for (let k = 0; k < 5; k++) some(actions)(some(pages)); });
	for (let i = 0; i < 40; i++) at(pick(150_000), () => tell(some(at_computer)()));
	const disturbed = pick(4) * 5, ended = disturbed > 0 && random() < 0.15 ? some(["d1", "d2"]) : undefined;
	for (let i = 0; i < disturbed; i++) at(pick(150_000), () => some(disturbances)());
	if (ended) at(pick(150_000), () => tell(`finish ${ended}`));
	await until(300_000);
	for (const it of pages) it.save();
	await until(400_000);
	await tell("dump");
	program.end();

	const left = pages.filter(({ device }) => device !== ended);
	totals.connections += world.connections;
	// The program has what the model has.
	const is_there = [...model.titles.keys()].filter((one) => !model.gone.has(one));
	expect(there.ids.length === is_there.length && there.ids.every((one, i) => !model.gone.has(one) && model.titles.get(one) === there.titles[i]), "the program has other songs than the model");
	for (const it of left) {
		const who = `${it.device}/${it.name}`;
		expect(it.line.state().is === "here", `${who} is ${text(it.line.state())}`);
		SEARCHED.forEach((searched, k) => {
			const wanted = there.ids.map((one, i) => ({ id: one, title: there.titles[i] })).filter((one) => one.title.toLowerCase().includes(searched));
			const { count, songs } = it.shown[k];
			expect(count === wanted.length && text(songs.map((one) => one && [one.id, one.title])) === text(wanted.map((one) => [one.id, one.title])), `${who} shows other songs for "${searched}": ${count}, not ${wanted.length}`);
		});
		const says = there.places[it.device];
		expect(it.says.is === "here" && it.says.back === says.back && it.says.forth === says.forth, `${who} says ${text(it.says)}, not ${text(says)}`);
		const history = model.history(it.device);
		expect((says.back !== undefined) === history.done.length > 0 && (says.forth !== undefined) === history.undone.length > 0, `${who}: ${text(says)} for ${history.done.length} and ${history.undone.length} steps`);
		expect(says.windows[it.name] === it.form, `${who}: ${says.windows[it.name]} is kept, not ${it.form}`);
		expect(it.view.text() !== "" || it.count === there.ids.length && text(it.rows) === text([1, 2, 101].map((i) => there.ids[i - 1])), `${who}: the view has other rows`);
	}
	for (const it of left) {
		if (!it.view.choice.many || !it.shown[0].count) continue;
		totals["with sets"]++;
		const chosen = model.chosen(it.view.choice.some());
		expect(it.view.text() !== "" || it.marked.size === Math.min(there.ids.length, PART), `${it.device}/${it.name}: only ${it.marked.size} rows are marked`);
		it.marked.forEach((is_chosen, one) => expect(is_chosen === chosen.has(one), `${it.device}/${it.name}: ${one} is ${chosen.has(one) ? "" : "not "}chosen`));
	}
	for (const it of pages) if (it.is_large) totals["said to be large"]++;
	if (ended) {
		expect(!(ended in there.places), `${ended} still has a place`);
		for (const it of pages) if (it.device === ended) expect(text(it.line.state()) === text({ is: "stopped", why: "not let in" }), `${ended} is ${text(it.line.state())}`);
	}
	for (const it of pages) {
		const who = `${it.device}/${it.name}`;
		for (const one of it.ops) {
			totals.changes++;
			totals[one.how]++;
			if (one.by === "view") totals["by views"]++;
			expect(one.times === 1, `${who}: ${one.key} ended ${one.times} times`);
			// Only what the program lost, or doesn't say any more, can be unknown.
			expect(one.how !== "unknown" || !has_power || it.device === ended, `${who}: ${one.key} is unknown, and the program lost nothing`);
			expect(disturbed > 0 || one.how === "done" || one.how === "refused", `${who}: ${one.key} is ${one.how}, with nothing in its way`);
		}
		expect(fits(it.ops, it.did), `${who}: what ended isn't what was done:\n  ${it.ops.map(({ key, how }) => `${how} ${key}`).join("\n  ")}\nand\n  ${it.did.map(({ key, how, is_lost, at }) => `${at} ${how}${is_lost ? " lost" : ""} ${key}`).join("\n  ")}`);
		expect(!it.kept.asking().is_busy(), `${who}: the keys still wait for something`);
		const endless = it.view.going.filter((one) => !one.is_gone()).length;
		expect(endless === 0 || it.device === ended, `${who}: ${endless} of delete and undo have no end`);
		expect(it.answered === it.asked || disturbed > 0 && it.answered < it.asked && it.problems.includes("dropped"), `${who}: ${it.answered} of ${it.asked} questions are answered`);
	}
	expect(disturbed > 0 || all_did.every(({ is_lost }) => !is_lost), "something is lost, with nothing in its way");
	for (const error of errors) bad.push(error.stack);
	if (show) console.log(crossed.join("\n"));
	for (const one of bad.slice(0, 6)) console.log(`seed ${seed}: ${one}`);
	return bad.length === 0;
}

let good = 0;
for (let seed = Number(first); seed <= Number(last); seed++) if (await run(seed)) good++;
const all = last - first + 1;
console.log(`${good} of ${all} runs good: ${Object.entries(totals).map(([name, n]) => `${n} ${name}`).join(", ")}`);
process.exitCode = good === all ? 0 : 1;
