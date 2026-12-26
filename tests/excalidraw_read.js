// What Excalidraw itself reads in a drawing: node excalidraw_read.js NODE_MODULES FILE. It's run without a browser, with jsdom in place of one, so widths of texts are made up.
// Prints each element as Excalidraw has it after it repaired what it didn't like, as JSON.
const [modules, file] = process.argv.slice(2)
const { JSDOM } = require(modules + "/jsdom")
const own = new JSDOM("<!doctype html>", { url: "http://localhost/", pretendToBeVisual: true }).window
for (const name of Object.getOwnPropertyNames(own)) if (!(name in globalThis)) try { globalThis[name] = own[name] } catch {}
globalThis.window = globalThis.self = own
own.Path2D = globalThis.Path2D = class { addPath() {} }
own.FontFace = globalThis.FontFace = class { load() { return Promise.resolve(this) } }
own.HTMLCanvasElement.prototype.getContext = () => ({ measureText: text => ({ width: text.length * 10 }) })
const excalidraw = require(modules + "/@excalidraw/excalidraw/dist/excalidraw.production.min.js")
const read = JSON.parse(require("fs").readFileSync(file, "utf8"))
const elements = excalidraw.restoreElements(read.elements, null, { repairBindings: true, refreshDimensions: false })
console.log(JSON.stringify(elements))
process.exit(0)
