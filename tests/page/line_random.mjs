// line_random.mjs <directory with the page> <handed.lua> <first seed> <last seed> [show]: page/line.js against lua/web/line.lua,
// which runs in LuaJIT (computer.lua). Clock and network are made here: messages take a random time, lines break with and
// without a word, there is no network for a while, and the program is started again, with or without what it had saved. In
// the end all is quiet, and the page has to show what the computer has. show: prints all that crossed the line.
import { spawn } from "node:child_process";
import { resolve } from "node:path";
const [page, made, first, last, show] = process.argv.slice(2);
const load = (name) => import(resolve(page, name));
const { line } = await load("line.js");
const { default: stand_ins } = await load("handed.js");
const { reader, reading } = await load("things/changes.js");
const root = resolve(import.meta.dirname, "../..");

const PLACES = [
	["p", "p"], [7, "7"], [true, "true"],
	[{ is: "tree", tree: { name: "r", inside: [{ name: "l", inside: [] }] } }, "tree 1"],
	[{ is: "song", song: { id: "s", title: "T", seconds: undefined } }, "song T"],
];
const totals = { done: 0, refused: 0, unknown: 0, answered: 0, dropped: 0, connections: 0 };

/** xorshift: numbers from 0 up to 1 */
function randomly(seed) {
	let x = Math.imul(seed, 2654435761) >>> 0 || 1;
	return () => {
		x ^= x << 13;
		x ^= x >>> 17;
		x ^= x << 5;
		x >>>= 0;
		return x / 2 ** 32;
	};
}

/** The program on the computer: ask(command) gives what it says to that, line by line. */
function computer() {
	const child = spawn(`${root}/bin/luajit`, [`${root}/tests/page/run_computer.lua`, made], { stdio: ["pipe", "pipe", "inherit"] });
	child.stdout.setEncoding("utf8");
	const lines = (async function* () {
		let rest = "";
		for await (const chunk of child.stdout) {
			// Not readline: that also ends a line at U+2028, which a title can have.
			const all = (rest + chunk).split("\n");
			rest = all.pop();
			yield* all;
		}
	})();
	return {
		async ask(command) {
			child.stdin.write(`${command}\n`);
			const said = [];
			for (;;) {
				const { value, done } = await lines.next();
				if (done) throw new Error("the program ended");
				if (value === ".") return said;
				said.push(value.match(/^(\S+) ?(\S*) ?([^]*)$/).slice(1));
			}
		},
		end: () => child.stdin.end(),
	};
}

async function run(seed) {
	const random = randomly(seed), pick = (n) => Math.floor(random() * n);
	const program = computer(), crossed = [], problems = [], errors = [], wires = new Map();
	let now = 0, order = 0, count = 0, queue = [], has_network = true, there;
	globalThis.reportError = (error) => errors.push(error);

	function at(ms, act) {
		const one = { at: now + ms, order: order++, act };
		queue.push(one);
		return () => { queue = queue.filter((other) => other !== one); };
	}
	/** way: "up" or "down". Nothing overtakes what was sent before it. */
	function deliver(wire, way, act) {
		wire[way] = Math.max(wire[way], now + 5 + pick(random() < 0.1 ? 4000 : 200));
		at(wire[way] - now, () => wire.is_cut ? undefined : act());
	}
	async function tell(command) {
		for (const [what, name, rest] of await program.ask(command)) {
			const wire = wires.get(name);
			if (what === "log" && !/^(a reading|a change)$/.test(`${name} ${rest.split(" ")[0]}`)) errors.push(new Error(`${name} ${rest}`));
			else if (what === "dump") there = JSON.parse(rest);
			else if (wire) {
				crossed.push(`${now} < ${name} ${what} ${rest}`);
				if (what === "send") deliver(wire, "down", () => wire.on.message(rest));
				else deliver(wire, "down", () => end(wire, Number(rest)));
			}
		}
	}
	function end(wire, code) {
		wires.delete(wire.name);
		if (!wire.is_left) wire.on.closed(code);
	}
	/** The line breaks: the page hears it soon or only by the silence, and the computer some time later. */
	function cut(wire, is_heard) {
		wire.is_cut = true;
		if (is_heard) at(pick(500), () => end(wire, 1006));
		at(pick(50_000), () => tell(`gone ${wire.name}`));
	}
	const the_line = line({
		stamp: "s1", now: () => now, later: at, soon: (act) => at(0, act), random, reload: () => false,
		say: (problem) => problems.push(problem.is), log: (message) => errors.push(new Error(message)),
		new_id: () => Array.from({ length: 32 }, () => "0123456789abcdef"[pick(16)]).join(""),
		connect(on) {
			const wire = { name: `${++count}`, on, up: now, down: now, is_cut: !has_network, is_left: false };
			totals.connections++;
			if (has_network) {
				wires.set(wire.name, wire);
				deliver(wire, "up", async () => {
					await tell(`connect ${wire.name}`);
					deliver(wire, "down", on.open);
				});
			} else at(100, () => end(wire, 1006));
			return {
				send(message) {
					crossed.push(`${now} > ${wire.name} ${message}`);
					deliver(wire, "up", () => tell(`msg ${wire.name} ${message}`));
				},
				close() {
					wire.is_left = true;
					if (!wire.is_cut) cut(wire, false);
				},
			};
		},
	});
	const { songs } = stand_ins(the_line);

	let shown = ["a", "b"], seen, is_due = true;
	const part = reader(() => {
		is_due = true;
		at(0, look);
	});
	function look() {
		if (!is_due) return;
		is_due = false;
		reading(part, () => {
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
		() => { for (const wire of wires.values()) if (!wire.is_cut) cut(wire, random() < 0.5); },
		() => {
			has_network = false;
			for (const wire of wires.values()) if (!wire.is_cut) cut(wire, true);
			at(pick(20_000), () => {
				has_network = true;
				if (random() < 0.5) the_line.again();
			});
		},
		() => tell(`restart ${random() < 0.5 ? "keep" : "lose"}`),
	];
	for (let i = 0; i < 60; i++) at(pick(100_000), () => actions[pick(actions.length)](i, "abcde"[pick(5)]));
	// Some run without any, so that all of theirs has to work.
	const disturbed = pick(3) * 4;
	for (let i = 0; i < disturbed; i++) at(pick(100_000), () => disturbances[pick(3)]());

	async function until(end_time) {
		while (now < end_time) {
			const next = queue.reduce((best, one) => !best || one.at < best.at || one.at === best.at && one.order < best.order ? one : best, undefined);
			const second = Math.floor(now / 1000 + 1) * 1000;
			if (!next || next.at > second) {
				now = second;
				await tell(`time ${now}`);
				continue;
			}
			queue.splice(queue.indexOf(next), 1);
			if (next.at > now) {
				now = next.at;
				await tell(`time ${now}`);
			}
			await next.act();
		}
	}
	await until(260_000);
	await tell("dump");
	program.end();

	const bad = [], text = JSON.stringify;
	const expect = (is_good, what) => { if (!is_good) bad.push(what); };
	expect(the_line.state().is === "here", `it is ${text(the_line.state())}`);
	const all = Object.keys(there.songs).sort();
	shown.forEach((id, i) => {
		const got = seen.of[i], title = there.songs[id];
		expect(id === "bad" ? got.is === "waiting" : title === undefined ? got.is === "gone" : got.is === "here" && got.song.title === title, `${id} is ${text(got)}, not ${title}`);
	});
	expect(seen.ids.is === "here" && seen.ids.ids.join() === all.join(), `ids: ${text(seen.ids)}, not ${all}`);
	expect(there.moved === 0 ? seen.count.is === "waiting" : seen.count === there.moved, `count: ${text(seen.count)}, not ${there.moved}`);
	const found = all.filter((id) => shown.includes(id));
	expect(seen.found.is === "found" && [...seen.found.by].every(([n, song]) => all[n - 1 - (shown.length > 1 ? 10 : 0)] === song.id && song.title === there.songs[song.id])
		&& seen.found.by.size === found.length && seen.found.first === found[0] && seen.found.who === (shown.length > 1 ? "me" : "you"), `found: ${text(seen.found)}`);
	for (const { to, ended } of renames) {
		const how = ended[0]?.is, times = there.done.filter((one) => one === to).length;
		totals[how]++;
		expect(ended.length === 1, `"${to}" ended ${ended.length} times`);
		expect(disturbed > 0 || how === "done" || how === "refused", `"${to}": ${how}, with nothing in its way`);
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
