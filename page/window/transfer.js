// What a browser gives when something is pasted or dropped, as a Given of lua/window/selections.lua.
//
//   given_of(data, event) -> a Given with `files`. event: of the drag; its keys, and the effect that the browser shows at the pointer. It has to be called while the event is handled, as the browser gives nothing afterwards. While something is only dragged over, just its types are known
/** @import { Given } from "./selections.js" */

/** The type under which browsers say that there are files. */
export const FILES = "Files";

/**
 * A file, or a folder with what list() gives.
 * is_bare: only bytes are on the clipboard, which the browser gives the name "image.png".
 * @typedef {{ name: string, file: File, list?: undefined, is_bare?: boolean } | { name: string, file?: undefined, list: () => Promise<Came[]>, is_bare?: undefined }} Came
 */
/** @typedef {Given & { files: Came[] }} GivenFiles */

/** Chrome has no classes with the names of the standard. @param {FileSystemEntry} entry @returns {entry is FileSystemFileEntry} */
const is_file = (entry) => entry.isFile;
/** @param {FileSystemEntry} entry @returns {entry is FileSystemDirectoryEntry} */
const is_folder = (entry) => entry.isDirectory;
/**
 * @param {FileSystemEntry} entry
 * @returns {Promise<Came>}
 */
async function came_of(entry) {
	const { name } = entry;
	if (is_file(entry)) return { name, file: await new Promise((resolve, reject) => entry.file(resolve, reject)) };
	return { name, list: async () => is_folder(entry) ? list(entry) : [] };
}
/**
 * @param {FileSystemDirectoryEntry} folder
 * @returns {Promise<Came[]>}
 */
async function list(folder) {
	const reader = folder.createReader(), all = [];
	for (;;) {
		/** Chrome gives at most 100 at a time, and none at the end. @type {FileSystemEntry[]} */
		const some = await new Promise((resolve, reject) => reader.readEntries(resolve, reject));
		if (some.length === 0) return Promise.all(all.map(came_of));
		all.push(...some);
	}
}

/**
 * @param {File[]} files
 * @returns {GivenFiles}
 */
export const given_files = (files) => ({ types: new Map([[FILES, true]]), read: (_, told) => told(undefined), take() {}, done() {}, files: files.map((file) => ({ name: file.name, file })) });

/**
 * @param {DataTransfer} data
 * @param {DragEvent} [event]
 * @returns {GivenFiles}
 */
export function given_of(data, event) {
	const texts = new Map(data.types.filter((type) => type !== FILES).map((type) => [type, data.getData(type)]));
	/** @type {Came[]} */
	const files = [];
	for (const item of data.items) {
		if (item.kind !== "file") continue;
		const entry = item.webkitGetAsEntry(), file = item.getAsFile();
		if (entry && is_folder(entry)) files.push({ name: entry.name, list: () => list(entry) });
		else if (file) files.push({ name: file.name, file, is_bare: !event && /^image\.\w+$/.test(file.name) && Date.now() - file.lastModified < 60_000 });
	}
	/** @type {Partial<Given>} */
	const of_drag = event ? {
		keys: () => ({ ctrl: event.ctrlKey, shift: event.shiftKey, alt: event.altKey }),
		shows(verb) { if (verb === "copy" || verb === "move" || verb === "link") data.dropEffect = verb; },
	} : {};
	return { ...of_drag, types: new Map(data.types.map((type) => [type, true])), read: (type, told) => told(texts.get(type)), take() {}, done() {}, files };
}
