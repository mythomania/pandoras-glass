-- Help while somebody writes: what is wrong and what could be there instead, how a word goes on, where something comes from.
--
--   Helper: open(text, told): an OpenText. close(told): it's no longer needed; all texts are closed then
--   NewText: name: how the file is called in the folder that the Helper was handed, with "/" between names, also if it isn't there yet. content: what is to be looked at, which can be other than what is in the file
--   OpenText: as it was when it was told, as a Document is. Nothing here changes a file. "not now" without again_in_ms, from anything here: whatever answered is gone, so the text has to be opened again
--     list_problems(told): sorted by where they are. "not now" if nobody knows yet, as the program is still busy with it. Some never say that nothing is wrong: then it stays at that
--     change(content, told): the OpenText with this content. Whatever is asked of the one before it fails from then on. If this fails, the text is closed
--     edit(edits, told): the same for whoever knows what changed: each has text instead of the bytes from from_byte to before to_byte, all in the content before, sorted and not overlapping. nil: then only change can be called
--     close(told)
--     complete(at_byte, told): how it could go on there. nil in what only looks for mistakes, as with all that follows
--     find_definitions(at_byte, told): where the thing whose name is there comes into being. find_uses(at_byte, told): where its name is, with that place
--     explain(at_byte, told): what there is to say about it, as Markdown; "" for nothing
--     rename(renaming, told): what has to change so that the thing at at_byte is called new_name everywhere
--   Problem: kind: "mistake": it's wrong; "doubt": it may be; "hint": it could be better. list_fixes(told): each of them mends it. related_places: others that explain why, with what they have to do with it
--   Fix, Completion: changes: what has to change for it. title, label: for people
--   TextPlace: seen_place: what is there, for a list of several; nil: whoever tells the place doesn't have it. name_text: what stands from from_byte to to_byte. line_text: the line that it begins in, line_number: from 1.
--     Of long ones only the beginning
--   TextChange: in the file with this name, instead of the bytes from from_byte (0 is the first) to before to_byte. All changes of a list speak of the files as they are before any of them
--
-- For any Helper:
--   helper.apply(content, name, changes) -> the content of this file with those of the changes that are about it, or nil and why
-- lua/writing/in_documents.lua finds the problems in a document.
local results = require("results")

local M = {}

--: local Running = results.Operation
--: NewText = { name = String, content = results.Content(String) }
--: TextChange = { name = String, from_byte = Number, to_byte = Number, text = results.Content(String) }
--: TextEdit = { from_byte = Number, to_byte = Number, text = results.Content(String) }
--: SeenPlace = { line_number = Number, line_text = results.Content(String), name_text = results.Content(String) }
--: TextPlace = { name = String, from_byte = Number, to_byte = Number, source_excerpt = Optional(SeenPlace) }
--: Fix = { title = results.Content(String), changes = List(TextChange) }
--: ProblemKind = OneOf("mistake", "doubt", "hint")
--: RelatedPlace = { related_place = TextPlace, how_related = results.Content(String) }
--: Problem = { from_byte = Number, to_byte = Number, diagnostic_severity = ProblemKind, message = results.Content(String), related_places = Optional(List(RelatedPlace)), list_fixes = results.ReadOnly(Function({ results.ResultCallback(List(Fix)) }, { Running })) }
--: Completion = { label = results.Content(String), explanation = Optional(results.Content(String)), changes = List(TextChange) }
--: Renaming = { at_byte = Number, new_name = results.Content(String) }
--: OpenText = { name = String, content = results.Content(String), list_problems = Function({ results.ResultCallback(List(Problem)) }, { Running }), change = results.Idempotent(Function({ results.Content(String), results.ResultCallback(OpenText) }, { Running })), edit = Optional(results.Idempotent(Function({ List(TextEdit), results.ResultCallback(OpenText) }, { Running }))), close = results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { Running })), complete = Optional(results.ReadOnly(Function({ Number, results.ResultCallback(List(Completion)) }, { Running }))), find_definitions = Optional(results.ReadOnly(Function({ Number, results.ResultCallback(List(TextPlace)) }, { Running }))), find_uses = Optional(results.ReadOnly(Function({ Number, results.ResultCallback(List(TextPlace)) }, { Running }))), explain = Optional(results.ReadOnly(Function({ Number, results.ResultCallback(results.Content(String)) }, { Running }))), rename = Optional(results.ReadOnly(Function({ Renaming, results.ResultCallback(List(TextChange)) }, { Running }))) }
--: LanguageAssistant = { open = Function({ NewText, results.ResultCallback(OpenText) }, { Running }), close = results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { Running })) }

function M.apply(content, name, changes)
	--: is(content, String); is(name, String); is(changes, List(TextChange))
	--: returns(Optional(String), Optional(String))
	local own, order = {}, {}
	--: is(own, List(TextChange)); is(order, Map(TextChange, Number))
	for i, one in ipairs(changes) do if one.name == name then own[#own + 1], order[one] = one, i end end
	table.sort(own, function(a, b)
		if a.from_byte ~= b.from_byte then return a.from_byte < b.from_byte end
		if a.to_byte ~= b.to_byte then return a.to_byte < b.to_byte end
		return (order[a] or 0) < (order[b] or 0)
	end)
	local out, at = {}, 0
	--: is(out, List(String))
	for _, one in ipairs(own) do
		if one.from_byte < at then return nil, "two of these edits overlap" end
		if one.to_byte > #content or one.to_byte < one.from_byte then return nil, "a change is about a place that isn't in this text" end
		out[#out + 1] = content:sub(at + 1, one.from_byte)
		out[#out + 1] = one.text
		at = one.to_byte
	end
	return table.concat(out) .. content:sub(at + 1), nil
end

return M
