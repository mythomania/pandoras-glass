// A clock and a network made here, between lines in Node (page/line.js) and a program in LuaJIT that says what the computer's side does:
// messages take a random time, lines break with and without a word, and there is no network for a while. All follows from the seed.
import { spawn } from "node:child_process";
import { resolve } from "node:path";

const root = resolve(import.meta.dirname, "../../..");

/** xorshift: numbers from 0 up to 1 */
export function randomly(seed) {
	let x = Math.imul(seed, 2654435761) >>> 0 || 1;
	return () => {
		x ^= x << 13;
		x ^= x >>> 17;
		x ^= x << 5;
		x >>>= 0;
		return x / 2 ** 32;
	};
}

/** ask(command) gives what the script says to that, line by line, up to one with only ".": what, a name, and the rest. */
export function computer(script, ...args) {
	const child = spawn(`${root}/bin/luajit`, [`${root}/lua/everything_tests/page/${script}`, ...args], { stdio: ["pipe", "pipe", "inherit"] });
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

/**
 * said(what, name, rest): what the program says that isn't for a line. The commands that it gets of its own: "time MS", "connect NAME WHO",
 * "msg NAME TEXT", "gone NAME".
 */
export function simulated({ random, program, said }) {
	const pick = (n) => Math.floor(random() * n), wires = new Map();
	let now = 0, order = 0, count = 0, queue = [], has_network = true;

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
	function end(wire, code) {
		wires.delete(wire.name);
		if (!wire.is_left) wire.on.closed(code);
	}
	async function tell(command) {
		for (const [what, name, rest] of await program.ask(command)) {
			const wire = wires.get(name);
			if (what !== "send" && what !== "close") said(what, name, rest);
			else if (wire) {
				world.crossed.push(`${now} < ${name} ${what} ${rest}`);
				if (what === "send") deliver(wire, "down", () => wire.on.message(rest));
				else deliver(wire, "down", () => end(wire, Number(rest)));
			}
		}
	}
	/** The line breaks: the page hears it soon or only by the silence, and the computer some time later. */
	function cut(wire, is_heard) {
		if (wire.is_cut) return;
		wire.is_cut = true;
		if (is_heard) at(pick(500), () => end(wire, 1006));
		at(pick(50_000), () => tell(`gone ${wire.name}`));
	}
	const world = {
		crossed: [], connections: 0, pick, at, tell,
		get now() { return now; },
		/** For page/line.js. */
		connect: (who) => (on) => {
			const wire = { name: `${++count}`, on, up: now, down: now, is_cut: !has_network, is_left: false };
			world.connections++;
			if (has_network) {
				wires.set(wire.name, wire);
				deliver(wire, "up", async () => {
					await tell(`connect ${wire.name} ${who}`);
					deliver(wire, "down", on.open);
				});
			} else at(100, () => end(wire, 1006));
			return {
				send(message) {
					world.crossed.push(`${now} > ${wire.name} ${message}`);
					deliver(wire, "up", () => tell(`msg ${wire.name} ${message}`));
				},
				close() {
					wire.is_left = true;
					cut(wire, false);
				},
			};
		},
		cut_all(is_heard) { for (const wire of wires.values()) cut(wire, is_heard()); },
		/** For so long. */
		no_network(ms, after) {
			has_network = false;
			world.cut_all(() => true);
			at(ms, () => {
				has_network = true;
				after();
			});
		},
		async until(end_time) {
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
		},
	};
	return world;
}
