// The page of tests/shared_test.lua: it shows shared.lua's songs, and hands what it has to the test.
import stand_ins from "./handed.js";
import { live } from "./live.js";
import stamp from "./stamp.js";
import { create_change_reader, track_reads } from "./object_store/change_tracking.js";

const problems = [];
const line = live({ stamp, say: (problem) => problems.push(problem.discriminator) });
const { songs } = stand_ins(line);
const shown = document.querySelector("p");
function show() {
	const [text] = track_reads(part, () => {
		const ids = songs.ids();
		const titles = ids.discriminator === "here" ? ids.ids.map((id) => songs.get(id)).map((one) => one.discriminator === "here" ? one.song.title : one.discriminator) : [];
		return `${line.state().why ?? line.state().discriminator}: ${titles.join(", ")}`;
	});
	shown.textContent = text;
}
const part = create_change_reader(() => queueMicrotask(show));
show();
Object.assign(globalThis, {
	problems, songs,
	rename: (id, to) => new Promise((ended) => songs.rename(id, to, (how) => ended(`${how.discriminator} ${how.why ?? ""}`))),
	ask: (now) => new Promise((go_on) => songs.all(now, (set) => go_on([...set].sort().join()))),
});
