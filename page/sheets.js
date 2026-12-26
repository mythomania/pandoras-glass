// The style sheets of looks that are only known in the page, such as those of the person's own look.json. The server's policy allows no style in the HTML, but these.
//
//   sheets(pictures, root) -> wear(page) -> whether the page looks different now. pictures(name): of the pictures that a look names. root: the article that the page is in
import * as styles from "./ui/styles.js";
/** @import { Page, Thing } from "./ui/things.js" */
/** @import { Sheet } from "./ui/looks.js" */
/** @import { Picture } from "./ui/markup.js" */

/**
 * What the style sheet depends on, besides the look: which kinds of things there are.
 * @param {Thing} thing
 * @returns {string}
 */
function kinds(thing) {
	const name = `${thing.kind} ${thing.look?.name ?? ""}`;
	return thing.kind === "group" ? `${name}(${thing.children.map(kinds).join()})` : name;
}

/** Those of pages that are one of several, which share them. @type {WeakMap<Sheet, Map<string, { sheet: CSSStyleSheet, name: string }>>} */
const shared = new WeakMap();
let count = 0;

/**
 * @param {(name: string) => Picture | undefined} pictures
 * @param {HTMLElement} root
 */
export function sheets(pictures, root) {
	/** @param {Page} page */
	return (page) => {
		const key = [page.main, ...page.side ? [page.side] : [], ...page.top, ...(page.dialogs ?? []).flatMap((one) => one.children)].map(kinds).join(), all = shared.get(page.look) ?? new Map();
		shared.set(page.look, all);
		let known = all.get(key);
		if (!known) {
			known = { sheet: new CSSStyleSheet(), name: `look${++count}` };
			// What is in the rows says `of` in its rules, and isn't asked for only to be looked at here.
			const { main } = page, bare = main.kind === "table" ? { ...main, source: { ...main.source, count: () => 0 } } : main;
			known.sheet.replaceSync(styles.css({ ...page, main: bare }, pictures, `.${known.name}`));
			all.set(key, known);
			document.adoptedStyleSheets.push(known.sheet);
		}
		if (root.dataset.look === known.name) return false;
		root.classList.remove(root.dataset.look ?? known.name);
		root.classList.add(known.name);
		root.dataset.look = known.name;
		return true;
	};
}

/**
 * For style sheets that are files.
 * @param {Map<Sheet, HTMLLinkElement>} links
 */
export function linked(links) {
	/** @param {Page} page */
	return (page) => {
		let is_other = false;
		for (const [sheet, link] of links) {
			const media = sheet === page.look ? "all" : "not all";
			if (link.media === media) continue;
			link.media = media;
			is_other = true;
		}
		return is_other;
	};
}
