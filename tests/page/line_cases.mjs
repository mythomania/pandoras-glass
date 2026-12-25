// line_cases.mjs <directory with the page>: page/line.js against a program that says exactly what a case has it say, with a
// clock of its own
import assert from "node:assert/strict";
import { resolve } from "node:path";
const [dir] = process.argv.slice(2);
const { line } = await import(resolve(dir, "line.js"));
const { reader: new_reader, reading: in_reading } = await import(resolve(dir, "things/changes.js"));
const reading = (part, f) => in_reading(part, f)[0];
const same = assert.deepEqual;

function world({ first = [], latest = ["kept.save"], reloads = false, random = 0.5 } = {}) {
	let now = 0, ids = 0, order = 0, queue = [];
	const at = (ms, f) => { const e = { at: now + ms, order: order++, f }; queue.push(e); return () => { queue = queue.filter((one) => one !== e); }; };
	const w = {
		wires: [], problems: [], reported: [], logged: [], reloaded: 0,
		run(ms = 0) {
			const until = now + ms;
			for (;;) {
				queue.sort((a, b) => a.at - b.at || a.order - b.order);
				if (!queue.length || queue[0].at > until) break;
				const one = queue.shift();
				now = one.at;
				one.f();
			}
			now = until;
		},
		get wire() { return w.wires.at(-1); },
		/** All entries since the last call. */
		said() { const all = w.wire.sent.splice(0).map((one) => JSON.parse(one)); return all.flat(); },
		messages() { return w.wire.sent.splice(0).map((one) => JSON.parse(one)); },
		tell(...entries) { w.wire.on.message(JSON.stringify(entries)); w.run(); },
		here(last = 0) { w.run(); w.wire.on.open(); w.run(); w.tell(["hello", last]); return w.said(); },
		get now() { return now; },
	};
	globalThis.reportError = (e) => w.reported.push(e);
	w.line = line({
		stamp: "s1", now: () => now, later: at, soon: (f) => at(0, f), random: () => random, latest, first,
		new_id: () => String(++ids).repeat(32).slice(0, 32), say: (p) => w.problems.push(p), log: (text) => w.logged.push(text), reload: () => { w.reloaded++; return reloads; },
		connect(on) { const one = { on, sent: [], closed: false, at: now }; w.wires.push(one); return { send: (t) => { assert(!one.closed, "sent after the end"); one.sent.push(t); }, close: () => { one.closed = true; } }; },
	});
	return w;
}
const text = (v) => (typeof v === "string" ? v : assert.fail("not a text"));
const P1 = "1".repeat(32), P2 = "2".repeat(32);
const cases = {
	"hello first, with what is read already, and no changes or questions before the answer"() {
		const w = world(), get = w.line.reading("t", "get", text), got = [];
		same(get(["a"]), { is: "waiting" });
		w.line.change("t", "set", ["a"], (how) => got.push(how));
		w.line.ask("t", "all", [], text, (v) => got.push(v));
		same(w.line.state(), { is: "connecting" });
		w.run();
		same(w.wire.sent, []);
		w.wire.on.open();
		w.run();
		same(w.messages(), [[["hello", "s1", P1, 0, 0]], [["read", 1, "t", "get", ["a"]]]]);
		w.tell(["hello", 0]);
		same(w.line.state(), { is: "here" });
		same(w.said(), [["change", 1, "t", "set", ["a"]], ["ask", 1, "t", "all", []]]);
		w.tell(["value", 1, "A"], ["done", 1], ["answer", 1, "all"]);
		same(get(["a"]), "A");
		same(got, [{ is: "done" }, "all"]);
		same(w.said(), [["known", 1]]);
		same([w.problems, w.reported], [[], []]);
	},
	"what came with the page is there at once, and is read all the same"() {
		const w = world({ first: [["t", "get", ["a"], "early"], ["t", "get", ["b"], "never read"], ["t", "get", ["c"], "same"]] }), get = w.line.reading("t", "get", text);
		let told = 0;
		const part = new_reader(() => told++), look = () => reading(part, () => [get(["a"]), get(["c"]), get(["d"])]);
		same(look(), ["early", "same", { is: "waiting" }]);
		w.line.change("t", "set", ["a"]);
		w.run();
		w.wire.on.open();
		w.run();
		same(w.messages(), [[["hello", "s1", P1, 0, 0]], [["read", 1, "t", "get", ["a"]], ["read", 2, "t", "get", ["c"]], ["read", 3, "t", "get", ["d"]]]]);
		w.tell(["hello", 0], ["value", 1, "now"], ["value", 2, "same"], ["value", 3, "D"]);
		same(w.said(), [["change", 1, "t", "set", ["a"]]]);
		same(told, 1);
		same(look(), ["now", "same", "D"]);
		// From then on it's old.
		same(get(["b"]), { is: "waiting" });
		same(w.reported, []);
	},
	"what came with the page stays while there is no line"() {
		const w = world({ first: [["t", "get", ["a"], "early"], ["t", "get", ["b"], "later"]] }), get = w.line.reading("t", "get", text);
		same(get(["a"]), "early");
		w.run();
		w.wire.on.closed(1006);
		w.run(1000);
		same([get(["a"]), get(["b"])], ["early", "later"]);
	},
	"values are there before anything is told of its end"() {
		const w = world(), get = w.line.reading("t", "get", text);
		let seen;
		get(["a"]);
		w.here();
		w.line.change("t", "set", [], () => { seen = get(["a"]); });
		w.run();
		w.tell(["done", 1], ["value", 1, "new"]);
		same(seen, "new");
	},
	"whoever reads is told once it is here, and of the state"() {
		const w = world(), get = w.line.reading("t", "get", text);
		let told = 0;
		const part = new_reader(() => told++), look = () => reading(part, () => [get(["a"]), w.line.state()]);
		look();
		w.run();
		w.wire.on.open();
		w.tell(["hello", 0]);
		same(told, 1);
		same(look()[1], { is: "here" });
		w.tell(["value", 1, "x"]);
		same(told, 2);
		same(look()[0], "x");
		w.wire.on.closed(1006);
		same(told, 3);
		same(look(), ["x", { is: "broken" }]);
	},
	"refused has its reason, and an error one of the page's own"() {
		const w = world(), got = [];
		w.here();
		for (let i = 0; i < 2; i++) w.line.change("t", "set", [i], (how) => got.push(how));
		w.line.change("t", "set", [2]);
		w.line.change("t", "set", [3]);
		w.run();
		w.tell(["refused", 1, "No."], ["refused", 2, ""], ["refused", 3, "Not that."], ["done", 4]);
		same(got[0], { is: "refused", why: "No." });
		assert(got[1].is === "refused" && got[1].why !== "");
		same(w.problems, [{ is: "refused", why: "Not that." }]);
		same(w.said().at(-1), ["known", 4]);
	},
	"at most 64 changes without an answer, known before the next"() {
		const w = world();
		w.here();
		for (let i = 1; i <= 70; i++) w.line.change("t", "set", [i], () => {});
		w.run();
		same(w.said().map((one) => one[1]), Array.from({ length: 64 }, (_, i) => i + 1));
		w.tell(["done", 1], ["done", 2]);
		same(w.said(), [["known", 2], ["change", 65, "t", "set", [65]], ["change", 66, "t", "set", [66]]]);
	},
	"at most 32 questions"() {
		const w = world(), got = [];
		w.here();
		for (let i = 1; i <= 34; i++) w.line.ask("t", "q", [i], text, (v) => got.push(v));
		w.run();
		same(w.said().length, 32);
		w.tell(["failed", "ask", 2]);
		same(w.said(), [["ask", 33, "t", "q", [33]]]);
		same(w.problems, [{ is: "failed" }]);
		w.tell(["answer", 33, "x"]);
		same(w.said(), [["ask", 34, "t", "q", [34]]]);
		same(got, ["x"]);
		w.wire.on.closed(1006);
		same(w.problems.slice(1), [{ is: "dropped" }]);
		w.line.ask("t", "q", [0], text, (v) => got.push(v));
		same(w.problems.length, 3);
		w.here();
		same(w.said(), []);
		same(got, ["x"]);
	},
	"questions of a broken line are never asked again, and take no room"() {
		const w = world(), got = [];
		w.here();
		for (let i = 1; i <= 40; i++) w.line.ask("t", "q", [i], text, (v) => got.push(v));
		w.run();
		w.wire.on.closed(1006);
		w.here();
		for (let i = 41; i <= 72; i++) w.line.ask("t", "q", [i], text, (v) => got.push(v));
		w.run();
		same(w.said().map((one) => [one[1], one[4][0]]), Array.from({ length: 32 }, (_, i) => [i + 1, i + 41]));
		w.tell(["answer", 1, "x"]);
		same(got, ["x"]);
	},
	"a reading that failed is said"() {
		const w = world(), get = w.line.reading("t", "get", text);
		get(["a"]);
		w.here();
		w.tell(["failed", "read", 1]);
		same(w.problems, [{ is: "failed" }]);
		same(get(["a"]), { is: "waiting" });
	},
	"what nobody reads is dropped after 5 s, and read anew later"() {
		const w = world(), get = w.line.reading("t", "get", text), part = new_reader(() => {});
		const look = (...ids) => reading(part, () => ids.map((id) => get([id])));
		look("a", "b");
		w.here();
		w.tell(["value", 1, "A"], ["value", 2, "B"]);
		look("a");
		w.said();
		w.run(5000);
		same(w.said(), []);
		look("a", "b");
		w.run(1000);
		look("a");
		w.run(5500);
		same(w.said(), []);
		w.run(1500);
		same(w.said(), [["drop", [2]]]);
		// One that was on its way is no mistake.
		w.tell(["value", 2, "late"]);
		same(w.line.state().is, "here");
		same(look("a", "b"), ["A", { is: "waiting" }]);
		w.run();
		same(w.said(), [["read", 3, "t", "get", ["b"]]]);
		w.tell(["value", 3, "B2"]);
		same(look("a", "b"), ["A", "B2"]);
	},
	"more readings at once than the program takes: the rest waits until what nobody reads is gone"() {
		const w = world(), get = w.line.reading("t", "get", text), part = new_reader(() => {});
		w.here();
		const sent = [];
		/** As the program counts them. */
		function count() {
			for (const entry of w.said()) {
				if (entry[0] === "read") sent.push(entry[1]);
				if (entry[0] === "drop") for (const r of entry[1]) sent.splice(sent.indexOf(r), 1);
				assert(sent.length <= 4096, `${sent.length} readings`);
			}
		}
		for (let i = 0; i < 5000; i++) reading(part, () => [get([i])]);
		reading(part, () => [get(["last"])]);
		w.run();
		count();
		w.run(500);
		count();
		same(sent.length, 1);
		w.tell(["value", sent[0], "x"]);
		same(get(["last"]), "x");
		same([w.line.state().is, w.logged], ["here", []]);
	},
	"more readings in use than the program takes: the page lives on, and says so once in its log"() {
		const w = world(), get = w.line.reading("t", "get", text), part = new_reader(() => {});
		w.here();
		reading(part, () => Array.from({ length: 4100 }, (_, i) => get([i])));
		w.run(20000);
		same(w.said().filter((entry) => entry[0] === "read").length, 4096);
		same([w.line.state().is, w.logged.length, w.problems], ["here", 1, []]);
		reading(part, () => [get([0]), get([4099])]);
		w.run(3000);
		const said = w.said();
		same(said.filter((entry) => entry[0] === "read").map((entry) => entry[4]), [[4099]]);
	},
	"scrolling on and on through too many never sends too many, nor keeps the rest from its turn"() {
		const w = world(), get = w.line.reading("t", "get", text), part = new_reader(() => {});
		w.here();
		let there = 0, most = 0, last = 0;
		for (let i = 0; i < 300; i++) {
			reading(part, () => Array.from({ length: 150 }, (_, n) => get([i * 150 + n])));
			w.run(16);
			for (const entry of w.said()) {
				if (entry[0] === "read") {
					there++;
					last = i;
				}
				if (entry[0] === "drop") there -= entry[1].length;
				most = Math.max(most, there);
			}
		}
		assert(most <= 4096 && last > 280, `${most} at once, the last ones at step ${last}`);
		same([w.line.state().is, w.logged], ["here", []]);
	},
	"what waits as the newest isn't lost without a word, and one is enough"() {
		const w = world();
		w.here();
		w.wire.on.closed(1006);
		w.line.change("kept", "save", [1]);
		w.run();
		w.wire.on.closed(4001);
		same(w.problems.map((one) => one.is), ["refused"]);
		for (const i of [2, 3, 4]) w.line.change("kept", "save", [i]);
		same(w.problems.length, 1);
		w.line.change("t", "set", [1]);
		same(w.problems.length, 2);

		const later = world();
		later.here();
		later.wire.on.closed(4001);
		same(later.problems, []);
		for (const i of [2, 3, 4]) later.line.change("kept", "save", [i]);
		same(later.problems.map((one) => one.is), ["refused"]);

		const on_its_way = world();
		on_its_way.here();
		for (const i of [2, 3, 4]) on_its_way.line.change("kept", "save", [i]);
		on_its_way.run();
		on_its_way.wire.on.closed(4001);
		same(on_its_way.problems.length, 1);
	},
	"the newest is sent again to a program that does not know this page any more"() {
		const w = world();
		w.here();
		w.line.change("kept", "save", [1]);
		w.line.change("kept", "save", [2]);
		w.run();
		w.wire.on.closed(1006);
		w.run();
		w.wire.on.open();
		w.tell(["hello", null]);
		w.wire.on.open();
		w.run();
		w.said();
		w.tell(["hello", 0]);
		same([w.said(), w.problems], [[["change", 1, "kept", "save", [2]]], []]);
	},
	"it says that it is there after 15 s, and in answer to that"() {
		const w = world();
		w.here();
		w.run(14900);
		same(w.messages(), []);
		w.run(1100);
		same(w.messages(), [[]]);
		w.run(13000);
		same(w.messages(), []);
		w.tell();
		same(w.messages(), [[]]);
	},
	"after 35 s of silence it begins anew"() {
		const w = world(), get = w.line.reading("t", "get", text);
		const part = new_reader(() => {});
		reading(part, () => get(["a"]));
		w.here();
		w.run(20000);
		w.tell(["value", 1, "x"]);
		reading(part, () => get(["a"]));
		w.run(34900);
		same(w.wires.length, 1);
		w.run(1100);
		same(w.wires.length, 2);
		same(w.wires[0].closed, true);
		same(w.line.state(), { is: "broken" });
		w.wire.on.open();
		same(w.messages()[0], [["hello", "s1", P1, 0, 0]]);
		same(get(["a"]), "x");
	},
	"a connection that never opens ends after 35 s too"() {
		const w = world();
		w.run(34000);
		same(w.wires.length, 1);
		w.run(2000);
		same(w.wires.length, 2);
	},
	"the silence counts from when it opened"() {
		const w = world();
		w.run(30000);
		w.wire.on.open();
		w.run(30000);
		same(w.wires.length, 1);
	},
	"it tries again at once, then after 1, 2, 4 … 30 s"() {
		const w = world(), waits = [];
		w.here();
		for (let i = 0; i < 9; i++) { const from = w.now, n = w.wires.length; w.wire.on.closed(1006); while (w.wires.length === n) w.run(100); waits.push(Math.round((w.now - from) / 1000)); }
		same(waits, [0, 1, 2, 4, 8, 16, 30, 30, 30]);
		w.here();
		w.wire.on.closed(1006);
		const early = w.wires.length;
		w.run(20000);
		same(w.wires.length, early);
		w.run(20000);
		w.here();
		w.run(10000);
		const n = w.wires.length;
		w.wire.on.closed(1001);
		w.run();
		same(w.wires.length, n + 1);
		w.wire.on.closed(1006);
		w.run();
		same(w.wires.length, n + 1);
		w.line.again();
		same(w.wires.length, n + 2);
		w.line.again();
		same(w.wires.length, n + 2);
		w.run(3000);
		same(w.wires.length, n + 2);
	},
	"the wait is up to a quarter longer or shorter"() {
		for (const [random, before, after] of [[0, 700, 800], [0.999, 1200, 1300]]) {
			const w = world({ random });
			w.run();
			w.wire.on.closed(1006);
			w.run();
			same(w.wires.length, 2);
			w.wire.on.closed(1006);
			w.run(before);
			same(w.wires.length, 2);
			w.run(after - before);
			same(w.wires.length, 3);
		}
	},
	"after a break only what has not arrived is sent again, with its number"() {
		const w = world(), got = [];
		w.here();
		for (let i = 1; i <= 4; i++) w.line.change("t", "set", [i], (how) => got.push([i, how.is]));
		w.run();
		w.tell(["done", 1]);
		w.said();
		w.wire.on.closed(1006);
		w.line.change("t", "set", [5], (how) => got.push([5, how.is, typeof how.why]));
		same(got, [[1, "done"], [5, "refused", "string"]]);
		w.run();
		w.wire.on.open();
		w.run();
		same(w.said(), [["hello", "s1", P1, 1, 4]]);
		w.tell(["hello", 2], ["done", 2]);
		same(w.said(), [["known", 2], ["change", 3, "t", "set", [3]], ["change", 4, "t", "set", [4]]]);
		w.tell(["done", 3], ["refused", 4, "x"]);
		same(got.slice(2), [[2, "done"], [3, "done"], [4, "refused"]]);
		w.line.change("t", "set", [6]);
		w.run();
		same(w.said(), [["known", 4], ["change", 5, "t", "set", [6]]]);
	},
	"if the program does not know this page any more, nobody knows, and it begins anew"() {
		const w = world(), got = [], get = w.line.reading("t", "get", text);
		get(["a"]);
		w.here();
		w.line.change("t", "set", [1], (how) => got.push(how));
		w.line.change("t", "set", [2]);
		w.run();
		w.wire.on.closed(1006);
		w.run();
		w.wire.on.open();
		w.tell(["hello", null], ["value", 1, "x"]);
		same(got, [{ is: "unknown" }]);
		same(w.problems, [{ is: "unknown" }]);
		same([w.wires.length, w.wires[1].closed], [3, true]);
		w.wire.on.open();
		w.run();
		same(w.said(), [["hello", "s1", P2, 0, 0], ["read", 1, "t", "get", ["a"]]]);
		w.tell(["hello", 0]);
		w.line.change("t", "set", [3]);
		w.run();
		same(w.said(), [["change", 1, "t", "set", [3]]]);
	},
	"it stops where it can't go on, and says why"() {
		for (const [code, why] of [[4000, "wrong"], [4001, "not let in"], [4002, "wrong"], [4003, "other stamp"]]) {
			const w = world(), got = [];
			w.here();
			w.line.change("t", "set", [], (how) => got.push(how.is));
			w.run();
			w.wire.on.closed(code);
			w.run(100000);
			same(w.line.state(), { is: "stopped", why });
			same(got, ["unknown"]);
			same(w.wires.length, 1);
			same(w.reloaded, code === 4003 ? 1 : 0);
			w.line.change("t", "set", [], (how) => got.push(how.is));
			w.line.change("kept", "save", [1]);
			w.line.ask("t", "q", [], text, () => {});
			w.line.again();
			same(got, ["unknown", "refused"]);
			same(w.problems.map((one) => one.is), ["refused", "dropped"]);
			same(w.wires.length, 1);
		}
		const w = world({ reloads: true });
		w.here();
		w.wire.on.closed(4003);
		w.run(100000);
		same([w.line.state().is, w.reloaded, w.wires.length], ["here", 1, 1]);
	},
	"what it can't have been told ends it"() {
		const bad = {
			"not JSON": "[", "not a list": "{}", "an unknown kind": '[["what",1]]', "a second hello": '[["hello",0]]', "a value of another type": '[["value",1,5]]',
			"an answer that nobody asked": '[["answer",9,"x"]]', "the end of a change that isn't": '[["done",9]]', "out of order": '[["done",2]]',
			"another failure": '[["failed","change",1]]', "a reason that isn't a text": '[["refused",1,5]]', "a number that isn't one": '[["value","1","x"]]',
		};
		for (const [name, message] of Object.entries(bad)) {
			const w = world();
			w.line.reading("t", "get", text)(["a"]);
			w.here();
			w.line.change("t", "set", [1], () => {});
			w.line.change("t", "set", [2], () => {});
			w.run();
			w.wire.on.message(message);
			same([name, w.line.state()], [name, { is: "stopped", why: "wrong" }]);
			same([w.wire.closed, w.reported.length], [true, 1]);
		}
		for (const last of [-1, 1, "0"]) { const w = world(); w.run(); w.wire.on.open(); w.tell(["hello", last]); same(w.line.state().is, "stopped"); }
		const early = world();
		early.line.reading("t", "get", text)(["a"]);
		early.run();
		early.wire.on.open();
		early.tell(["value", 1, "x"]);
		same(early.line.state().is, "stopped");
		const w = world();
		w.here();
		w.line.change("t", "set", [1], () => {});
		w.run();
		w.tell(["done", 1]);
		w.wire.on.closed(1006);
		w.run();
		w.wire.on.open();
		w.tell(["hello", 0]);
		same(w.line.state().is, "stopped");
	},
	"an error of one that hears its end doesn't keep the others from theirs"() {
		const w = world(), got = [];
		w.here();
		w.line.change("t", "set", [1], () => { throw new Error("mine"); });
		w.line.change("t", "set", [2], (how) => got.push(how.is));
		w.run();
		w.tell(["done", 1], ["done", 2]);
		same(got, ["done"]);
		same(w.reported.length, 1);
		same(w.line.state().is, "here");
	},
	"of kept.save only the newest waits for the line"() {
		const w = world();
		w.line.change("kept", "save", [0]);
		same(w.here().slice(1), [["change", 1, "kept", "save", [0]]]);
		w.tell(["done", 1]);
		w.wire.on.closed(1006);
		for (const i of [1, 2, 3]) w.line.change("kept", "save", [i]);
		same(w.problems, []);
		w.run();
		w.wire.on.open();
		w.run();
		same(w.said().length, 1);
		w.tell(["hello", 1]);
		same(w.said(), [["change", 2, "kept", "save", [3]]]);
	},
	"much goes in several messages, and too much not at all"() {
		const w = world(), got = [], long = "x".repeat(2_000_000);
		w.here();
		for (const i of [1, 2, 3]) w.line.change("t", "set", [i, long], () => {});
		w.run();
		const all = w.messages();
		same(all.map((one) => one.map((entry) => entry[1])), [[1], [2], [3]]);
		for (const some of [long, long, "a", "b"]) w.line.change("t", "set", [some], () => {});
		w.run();
		same(w.messages().map((one) => one.map((entry) => entry[1])), [[4], [5, 6, 7]]);
		w.line.change("t", "set", [long + long], (how) => got.push(how));
		same(got[0].is, "refused");
		w.run();
		same(w.messages(), []);
	},
	"one message for all that comes at once"() {
		const w = world(), get = w.line.reading("t", "get", text);
		w.here();
		get(["a"]);
		get(["b"]);
		w.line.change("t", "set", []);
		w.run();
		same(w.messages().length, 1);
		w.tell(["value", 1, "A"]);
		same(w.messages(), []);
	},
};
let bad = 0;
for (const [name, run] of Object.entries(cases)) {
	try { run(); } catch (error) { bad++; console.log(`${name}: ${error.stack.split("\n").slice(0, 24).join("\n")}`); }
}
console.log(`${Object.keys(cases).length - bad} of ${Object.keys(cases).length} cases good`);
process.exitCode = bad ? 1 : 0;
