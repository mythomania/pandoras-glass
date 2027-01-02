-- Texts as the documents that they are, for who can't read them itself, such as a web page.
--
--   RenderedTexts: read(what, told). format: one of pdog.document_formats. The text comes along, as it may not be saved yet; for formats that aren't text it's "", and the file is read. file: which one it is, as far as it's known; is_once: links to pictures on the web are left out, as all are loaded
--       from: `next` of the piece before; nil: from the beginning
--     read_beginning({ file, format }, told): its first blocks, for a preview: no pictures, only what they are called. Fails if there is nothing to see
--     find_block({ text, format, number }, told): the byte of the text where a block begins. number: of the elements directly in the <div>, from 1
--     load_picture({ file, format, address, is_once }, told): a picture that the document has on the web, or in itself. is_once: the person wants it now, whatever the rules say (pdog.web_access)
--     allow_pictures(file, told): from now on, all pictures of this file may be loaded. nil: this device can't decide that
--   Rendered: html: one <div class="body">, without anything that runs or loads something. Links lead where the text says, but only to http:, https:, mailto: or addresses without a scheme. Pictures have their address in data-src.
--       Where one on the web may not be loaded, there's a link as pdog.link_targets has it (`offer`)
--     next: it was only a piece, and the following one is read from there; nil: that was all. Only a sillytavern_chat comes in pieces
--     css: for a shadow tree with this in it. Its colors are --ink, --pale, --line, --accent and --raised
-- pdog.rendering_texts has it.
local files = require("files.file")
local results = require("results")

--: local File = files.File
--: local Running = results.Operation
--: What = { format = String, text = results.Content(String), file = Optional(File), is_once = Boolean, from = Optional(String) }
--: Beginning = { format = String, file = File }
--: Rendered = { html = results.Content(String), css = String, next = Optional(String) }
--: Block = { format = String, text = results.Content(String), number = Number }
--: Picture = { format = String, file = Optional(File), address = results.Content(String), is_once = Boolean }
local RenderedTexts = {} --: is_interface(RenderedTexts)
function RenderedTexts.read(rendered_text_request, on_rendered_texts_read_result)
	--: is(rendered_text_request, What)
	--: is(on_rendered_texts_read_result, results.ResultCallback(Rendered))
	--: returns(Running)
end
function RenderedTexts.read_beginning(text_beginning_request, on_rendered_texts_read_beginning_result)
	--: is(text_beginning_request, Beginning)
	--: is(on_rendered_texts_read_beginning_result, results.ResultCallback(Rendered))
	--: returns(Running)
end
function RenderedTexts.find_block(text_block_request, on_rendered_texts_find_block_result)
	--: is(text_block_request, Block)
	--: is(on_rendered_texts_find_block_result, results.ResultCallback(Optional(Number)))
	--: returns(Running)
end
function RenderedTexts.load_picture(text_picture_request, on_rendered_texts_load_picture_result)
	--: is(text_picture_request, Picture)
	--: is(on_rendered_texts_load_picture_result, results.ResultCallback(File))
	--: returns(Running)
end
RenderedTexts.allow_pictures = {} --: is_interface_field(RenderedTexts.allow_pictures, Optional(Function({ File, results.ResultCallback(results.NoValue) }, { Running })))

local rendered_texts_interface_function_effects = {
	[RenderedTexts.read] = { changes_nothing_observable = true },
	[RenderedTexts.read_beginning] = { changes_nothing_observable = true },
	[RenderedTexts.find_block] = { changes_nothing_observable = true },
	[RenderedTexts.load_picture] = { changes_nothing_observable = true, always_returns_same_result = true },
	[RenderedTexts.allow_pictures] = { is_safe_to_repeat = true },
}
--: is(rendered_texts_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { RenderedTexts = RenderedTexts, rendered_texts_interface_function_effects = rendered_texts_interface_function_effects }
