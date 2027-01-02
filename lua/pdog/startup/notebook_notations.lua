-- Creates the notations for reading the notes in a folder without opening a notebook. The notebook's own settings aren't read.
local board_readers = require("boards.reader")
local day_names = require("notes.day_names")
local html_serializers = require("documents.html_serializer")
local markup_parsers_and_serializers = require("pdog.startup.markup_parsers_and_serializers")
local note_files = require("pdog.note_files")
local notebook_backend = require("notes.notebook_backend")
local results = require("results")

local M = {}

function M.create_notebook_notation(notebook_kind, html_serializer, event_loop, clock, canvas_codec)
	--: is(notebook_kind, note_files.Kind); is(html_serializer, html_serializers.HtmlSerializer); is(event_loop, results.EventLoop)
	--: is(clock, day_names.Clock); is(canvas_codec, board_readers.BoardCodec)
	--: returns(notebook_backend.Notation)
	if notebook_kind == "org" then
		return require("notes.org").notation({ org_parser = markup_parsers_and_serializers.create_org_parser(event_loop), org_serializer = markup_parsers_and_serializers.create_org_serializer(), clock = clock, file_conventions = nil })
	elseif notebook_kind == "logseq" then
		local logseq = require("notes.logseq")
		return logseq.notation({ markdown_parser = markup_parsers_and_serializers.create_markdown_parser(html_serializer, event_loop, logseq.LOGSEQ_MARKDOWN_SYNTAX), markdown_serializer = markup_parsers_and_serializers.create_markdown_serializer(html_serializer, logseq.LOGSEQ_MARKDOWN_SYNTAX), clock = clock, settings = "" })
	else
		local obsidian = require("notes.obsidian")
		return obsidian.notation({ markdown_parser = markup_parsers_and_serializers.create_markdown_parser(html_serializer, event_loop, obsidian.OBSIDIAN_MARKDOWN_SYNTAX), markdown_serializer = markup_parsers_and_serializers.create_markdown_serializer(html_serializer, obsidian.OBSIDIAN_MARKDOWN_SYNTAX), clock = clock, settings = {}, boards = canvas_codec })
	end
end

return M
