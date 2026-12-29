// Starts a browser as the tests do, shows it a page, and ends it: for lua/everything_tests/by_hand/apart_test.lua, which looks at what it has written where.
//   bun data/tests/apart.js chromium|firefox BINARY DIR
import { launch } from "../../tools/css/driver.js";

const [kind, binary, dir] = process.argv.slice(2);
const browser = await launch(kind, binary, dir);
await browser.open("data:text/html,<p>here", 400, 300);
const said = await browser.evaluate("document.body.textContent");
await browser.end();
if (said !== "here") throw new Error(`it says ${said}`);
