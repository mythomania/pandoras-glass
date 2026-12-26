// The page of tests/pages_page_test.lua: two documents beside other things, as frames.
import * as keeping from "./ui/kept.js";
import { sheet } from "./ui/looks.js";
import { show } from "./show.js";

const look = sheet(new Map());
/** @param {string} name */
const one = (name) => ({ kind: "document", key: name, document: name, label: name });
show({
	kept: keeping.new(undefined), styles: new Map(), documents: (name) => `${name}.html`,
	page: () => ({ title: "Documents", look, top: [{ kind: "text", key: "beside", text: "Beside them" }], main: { kind: "group", key: "all", children: [one("short"), one("long")] } }),
});
