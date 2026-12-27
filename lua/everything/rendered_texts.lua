-- Texts as the documents that they are, for who can't read them itself, such as a web page.
--
--   RenderedTexts: read(what, told). what: Markdown. The text comes along, as it may not be saved yet
--   Rendered: html: one <div class="body">, without anything that runs or loads something. Links lead where the text says, but only to http:, https:, mailto: or addresses without a scheme. Pictures have their address in data-src
--     css: for a shadow tree with this in it. Its colors are --ink, --pale, --line, --accent and --raised
-- everything.rendering_texts has it.
local results = require("results")

--: local Running = results.Running
--: What = { text = results.Content(String) }
--: Rendered = { html = results.Content(String), css = String }
--: RenderedTexts = { read = results.ReadOnly(Function({ What, results.Told(Rendered) }, { Running })) }

return {}
