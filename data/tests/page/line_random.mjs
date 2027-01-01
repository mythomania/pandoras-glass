// line_random.mjs <directory with the page> <handed.lua> <first seed> <last seed> [show]: page/line.js against lua/web/shared_object_server.lua,
// which runs in LuaJIT (platform.lua), over a network that breaks (simulated.mjs), and the program is started again, with or without what it had saved. In
// the end all is quiet, and the page has to show what the computer has. show: prints all that crossed the line.
import { resolve } from "node:path";
import { computer, randomly, simulated } from "./simulated.mjs";
const [page, made, first, last, show] = process.argv.slice(2);
const load = (name) => import(resolve(page, name));
const { line } = await load("line.js");
const { default: stand_ins } = await load("handed.js");
const { create_change_reader, track_reads } = await load("object_store/change_tracking.js");

const PLACES = [
	["p", "p"], [7, "7"], [true, "true"],
	[{ discriminator: "tree", tree: { name: "r", inside: [{ name: "l", inside: [] }] } }, "tree 1"],
	[{ discriminator: "song", song: { id: "s", title: "T", seconds: undefined } }, "song T"],
];
const totals = { done: 0, refused: 0, unknown: 0, answered: 0, dropped: 0, connections: 0 };

async function run(seed) {
	const random = randomly(seed), program = computer("run_computer.lua", made), problems = [], errors = [];
	let there;
	globalThis.reportError = (error) => errors.push(error);
	const world = simulated({
		random, program,
		said(what, name, rest) {
			if (what === "dump") there = JSON.parse(rest);
			else if (what !== "log" || !/^(a reading|a change)$/.test(`${name} ${rest.split(" ")[0]}`)) errors.push(new Error(`${name} ${rest}`));
		},
	});
	const { at, pick, tell, until, crossed } = world;
	const the_line = line({
		stamp: "s1", now: () => world.now, later: at, soon: (act) => at(0, act), random, reload: () => false,
		say: (problem) => problems.push(problem.discriminator), log: (message) => errors.push(new Error(message)),
		new_id: () => Array.from({ length: 32 }, () => "0123456789abcdef"[pick(16)]).join(""),
		connect: world.connect("device"),
	});
	const { songs } = stand_ins(the_line);

	let shown = ["a", "b"], seen, is_due = true;
	const part = create_change_reader(() => {
		is_due = true;
		at(0, look);
	});
	function look() {
		if (!is_due) return;
		is_due = false;
		track_reads(part, () => {
			seen = {
				of: shown.map((id) => songs.get(id)), ids: songs.ids(), count: songs.titles.count(),
				found: songs.find(new Set(shown), shown.length > 1 ? 10 : undefined),
			};
			return true;
		});
	}
	look();

	const renames = [], questions = [], moves = [];
	const actions = [
		function rename(i, id) {
			const to = ["", `boom${i}`, "late"][pick(20)] ?? `t${i} "ä\u2028`;
			const one = { to, ended: [] };
			renames.push(one);
			songs.rename(id, to, (how) => one.ended.push(how));
		},
		function show_others() {
			shown = ["a", "b", "c", "d", "bad", "slow"].filter(() => random() < 0.5);
			is_due = true;
			look();
		},
		function ask() {
			const one = [];
			questions.push(one);
			songs.all(random() < 0.5, (set) => one.push(set));
		},
		function move(i) {
			const [place, text] = PLACES[pick(PLACES.length)];
			moves.push(`move a=1,k=${i} ${text}`);
			songs.move(new Map([["k", i], ["a", 1]]), place);
		},
		(i, id) => tell(`own ${id} ${random() < 0.3 ? "" : `own${i}`}`),
	];
	const disturbances = [
		() => world.cut_all(() => random() < 0.5),
		() => world.no_network(pick(20_000), () => { if (random() < 0.5) the_line.again(); }),
		() => tell(`restart ${random() < 0.5 ? "keep" : "lose"}`),
	];
	for (let i = 0; i < 60; i++) at(pick(100_000), () => actions[pick(actions.length)](i, "abcde"[pick(5)]));
	// Some run without any, so that all of theirs has to work.
	const disturbed = pick(3) * 4;
	for (let i = 0; i < disturbed; i++) at(pick(100_000), () => disturbances[pick(3)]());

	await until(100_000);
	// Each "late" is given up after a minute (LONGEST in web.shared_object_server), and those after it wait so long: one after the other, all of them have to end.
	await until(260_000 + 61_000 * renames.filter(({ to }) => to === "late").length);
	await tell("dump");
	program.end();
	totals.connections += world.connections;

	const bad = [], text = JSON.stringify;
	const expect = (is_good, what) => { if (!is_good) bad.push(what); };
	expect(the_line.state().discriminator === "here", `it is ${text(the_line.state())}`);
	const all = Object.keys(there.songs).sort();
	shown.forEach((id, i) => {
		const got = seen.of[i], title = there.songs[id];
		expect(id === "bad" ? got.discriminator === "waiting" : title === undefined ? got.discriminator === "gone" : got.discriminator === "here" && got.song.title === title, `${id} is ${text(got)}, not ${title}`);
	});
	expect(seen.ids.discriminator === "here" && seen.ids.ids.join() === all.join(), `ids: ${text(seen.ids)}, not ${all}`);
	expect(there.moved === 0 ? seen.count.discriminator === "waiting" : seen.count === there.moved, `count: ${text(seen.count)}, not ${there.moved}`);
	const found = all.filter((id) => shown.includes(id));
	expect(seen.found.discriminator === "found" && [...seen.found.by].every(([n, song]) => all[n - 1 - (shown.length > 1 ? 10 : 0)] === song.id && song.title === there.songs[song.id])
		&& seen.found.by.size === found.length && seen.found.first === found[0] && seen.found.who === (shown.length > 1 ? "me" : "you"), `found: ${text(seen.found)}`);
	for (const { to, ended } of renames) {
		const how = ended[0]?.discriminator, times = there.done.filter((one) => one === to).length;
		totals[how]++;
		expect(ended.length === 1, `"${to}" ended ${ended.length} times`);
		// "boom…" raises an error in the program, and "late" never says how it ended (lua/pdog_tests/page/shared.lua).
		const is_unclear = to.startsWith("boom") || to === "late";
		expect(disturbed > 0 || how === "done" || how === "refused" || is_unclear && how === "unknown", `"${to}": ${how}, with nothing in its way`);
		if (to.startsWith("t")) expect(how === "done" ? times === 1 : how === "refused" ? times === 0 : times <= 1, `"${to}" is ${how} and was done ${times} times`);
		else expect(how !== "done", `"${to}" is done`);
	}
	for (const one of new Set(moves)) expect(there.done.filter((other) => other === one).length <= 1, `${one} was done twice`);
	const moved = moves.filter((one) => there.done.includes(one)).length;
	expect(there.moved === there.done.filter((one) => one.startsWith("move ")).length && moved === there.moved, "something else was moved");
	expect(moved === moves.length || problems.some((one) => one === "refused" || one === "unknown"), "a move is lost without a word");
	const answered = questions.filter((one) => one.length === 1 && one[0] instanceof Set).length;
	totals.answered += answered;
	totals.dropped += questions.length - answered;
	expect(questions.every((one) => one.length <= 1), "a question was answered twice");
	expect(answered === questions.length || disturbed > 0 && problems.includes("dropped"), "a question is lost without a word");
	expect(disturbed > 0 || moved === moves.length, "a move is lost, with nothing in its way");
	for (const error of errors) bad.push(error.stack);
	if (show) console.log(crossed.join("\n"));
	for (const one of bad) console.log(`seed ${seed}: ${one}`);
	return bad.length === 0;
}

let good = 0;
for (let seed = Number(first); seed <= Number(last); seed++) if (await run(seed)) good++;
const all = last - first + 1;
console.log(`${good} of ${all} runs good: ${Object.entries(totals).map(([name, n]) => `${n} ${name}`).join(", ")}`);
process.exitCode = good === all ? 0 : 1;
