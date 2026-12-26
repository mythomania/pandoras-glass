-- What is wrong in the text of a document (documents.document), as a Helper sees it.
--
--   in_documents.list_problems(tools, helper, blocks, told): each with the Passage that it is about. What is code, a formula or a citation isn't looked at
local documents = require("documents.document")
local helpers = require("writing.helper")
local results = require("results")

local M = {}

--: ProblemInDocument = { passage = documents.Passage, problem = helpers.Problem }
--: Laid = { block = documents.TextBlock, from_byte = Number }
function M.list_problems(tools, helper, blocks, told)
	--: is(tools, results.Tools); is(helper, helpers.Helper); is(blocks, List(documents.Block)); is(told, results.Told(List(ProblemInDocument)))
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
--: is_function(M.list_problems, { results.Tools, helpers.Helper, List(documents.Block), results.Told(List(ProblemInDocument)) }, { results.Running })

return M
