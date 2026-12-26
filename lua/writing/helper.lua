-- Help while somebody writes: what is wrong and what could be there instead, how a word goes on, where something comes from.
--
--   Helper: open(text, told): an OpenText. close(told): it's no longer needed; all texts are closed then
--   NewText: name: how the file is called in the folder that the Helper was handed, with "/" between names, also if it isn't there yet. content: what is to be looked at, which can be other than what is in the file
--   OpenText: as it was when it was told, as a Document is. Nothing here changes a file
--     list_problems(told): sorted by where they are. "not now" if nobody knows yet, as the program is still busy with it. Some never say that nothing is wrong: then it stays at that
--     change(content, told): the OpenText with this content. Whatever is asked of the one before it fails from then on
--     close(told)
--     complete(at_byte, told): how it could go on there. nil in what only looks for mistakes, as with all that follows
--     find_definitions(at_byte, told): where the thing whose name is there comes into being. find_uses(at_byte, told): where its name is, with that place
--     explain(at_byte, told): what there is to say about it, as Markdown; "" for nothing
--     rename(renaming, told): what has to change so that the thing at at_byte is called new_name everywhere
--   Problem: kind: "mistake": it's wrong; "doubt": it may be; "hint": it could be better. list_fixes(told): each of them mends it
--   Fix, Completion: changes: what has to change for it. title, label: for people
--   TextChange: in the file with this name, instead of the bytes from from_byte (0 is the first) to before to_byte. All changes of a list speak of the files as they are before any of them
--
-- For any Helper:
--   helper.apply(content, name, changes) -> the content of this file with those of the changes that are about it, or nil and why
--   helper.list_problems_in(tools, helper, blocks, told): the problems in the text of a document (documents.document), as Passages. What is code, a formula or a citation isn't looked at
local documents = require("documents.document")
local results = require("results")

local M = {}

--: local Running = results.Running
--: NewText = { name = String, content = String }
--: TextChange = { name = String, from_byte = Number, to_byte = Number, text = String }
--: TextPlace = { name = String, from_byte = Number, to_byte = Number }
--: Fix = { title = String, changes = List(TextChange) }
--: Problem = { from_byte = Number, to_byte = Number, kind = OneOf("mistake", "doubt", "hint"), message = String, list_fixes = Function({ results.Told(List(Fix)) }, { Running }) }
--: Completion = { label = String, explanation = Optional(String), changes = List(TextChange) }
--: Renaming = { at_byte = Number, new_name = String }
--: OpenText = { name = String, content = String, list_problems = Function({ results.Told(List(Problem)) }, { Running }), change = Function({ String, results.Told(OpenText) }, { Running }), close = Function({ results.Told(results.Nothing) }, { Running }), complete = Optional(Function({ Number, results.Told(List(Completion)) }, { Running })), find_definitions = Optional(Function({ Number, results.Told(List(TextPlace)) }, { Running })), find_uses = Optional(Function({ Number, results.Told(List(TextPlace)) }, { Running })), explain = Optional(Function({ Number, results.Told(String) }, { Running })), rename = Optional(Function({ Renaming, results.Told(List(TextChange)) }, { Running })) }
--: Helper = { open = Function({ NewText, results.Told(OpenText) }, { Running }), close = Function({ results.Told(results.Nothing) }, { Running }) }
--: ProblemInDocument = { passage = documents.Passage, problem = Problem }

function M.apply(content, name, changes)
	--: is(content, String); is(name, String); is(changes, List(TextChange))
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
		if one.from_byte < at then return nil, "two of these changes are about the same place" end
		if one.to_byte > #content or one.to_byte < one.from_byte then return nil, "a change is about a place that isn't in this text" end
		out[#out + 1] = content:sub(at + 1, one.from_byte)
		out[#out + 1] = one.text
		at = one.to_byte
	end
	return table.concat(out) .. content:sub(at + 1), nil
end
--: is_function(M.apply, { String, String, List(TextChange) }, { Optional(String), Optional(String) })

--: Laid = { block = documents.TextBlock, from_byte = Number }
function M.list_problems_in(tools, helper, blocks, told)
	--: is(tools, results.Tools); is(helper, Helper); is(blocks, List(documents.Block)); is(told, results.Told(List(ProblemInDocument)))
	local laid, out, length = {}, {}, 0
	--: is(laid, List(Laid)); is(out, List(String))
	for _, block in ipairs(documents.texts(blocks)) do
		if block.is == "code" then continue
		else
			laid[#laid + 1] = { block = block, from_byte = length }
			out[#out + 1] = block.text
			length = length + #block.text + 2
		end
	end
	local steps = results.steps()
	steps.now(helper.open({ name = "text.txt", content = table.concat(out, "\n\n") }, function(opened)
		if opened.is ~= "done" then return told(opened) end
		local text = opened.value
		steps.now(text.list_problems(function(listed)
			-- What was found counts, also if it can't be closed.
			text.close(function()
				if listed.is ~= "done" then return told(listed) end
				local all, at = {}, 1
				--: is(all, List(ProblemInDocument))
				for _, problem in ipairs(listed.value) do
					while true do
						local following = laid[at + 1]
						if not following or following.from_byte > problem.from_byte then break end
						at = at + 1
					end
					local where = laid[at]
					if where then
						local from_byte, to_byte = problem.from_byte - where.from_byte, problem.to_byte - where.from_byte
						local is_wanted = to_byte <= #where.block.text
						for _, mark in ipairs(where.block.marks) do
							local is_left_out = mark.is == "code" or mark.is == "formula" or mark.is == "citation" or mark.is == "deletion"
							if is_left_out and mark.from_byte < to_byte and mark.to_byte > from_byte then is_wanted = false end
						end
						if is_wanted then all[#all + 1] = { passage = { block = where.block, from_byte = from_byte, to_byte = to_byte }, problem = problem } end
					end
				end
				told(results.done(all))
			end)
		end))
	end))
	return steps.running
end
--: is_function(M.list_problems_in, { results.Tools, Helper, List(documents.Block), results.Told(List(ProblemInDocument)) }, { Running })

return M
