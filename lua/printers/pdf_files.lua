-- pdf_files(tools, folder) -> a printers.printer.Printer that puts each document into this folder, wherever that is, as a file with its title as the name.
local folders = require("folders.folder")
local printers = require("printers.printer")
local results = require("results")

-- What most folders take for a name, less ".pdf" and a number.
local MOST_NAME = 240
-- A file is what it is: whoever prints it later chooses.
local CHOICES = { most_copies = 1, sides = {}, papers = {}, trays = {}, can_choose_pages = false }
--: is(CHOICES, printers.Choices)

return function(tools, folder)
	--: is(tools, results.EventLoop)
	--: is(folder, folders.Folder)
	return { find_choices = function(told) return results.deliver_later(tools, told, results.success(CHOICES)) end, print_pdf = function(document, told)
		--: is(document, printers.Pdf)
		--: is(told, results.ResultCallback(results.NoValue))
		local problem = printers.problem_of_pdf(document, CHOICES)
		if problem then return results.deliver_later(tools, told, results.failed(problem)) end
		local title, steps = printers.shortened(document.title:gsub("[/%c]", "-"), MOST_NAME), results.create_operation_sequence()
		if not title:find("%S") then title = "untitled" end
		-- before: the name that couldn't be used the last time.
		local function try(before)
			--: is(before, Optional(String))
			--: returns()
			steps.set_current_operation(results.list_all_ignoring_data_losses(folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.discriminator ~= "done" then return told(listed) end
				local taken, number, name = {}, 1, title .. ".pdf"
				--: is(taken, Set(String))
				for _, one in ipairs(listed.value) do taken[one.name] = true end
				while taken[name] do
					number = number + 1
					name = ("%s %d.pdf"):format(title, number)
				end
				local add_file = folder.add_file
				if not add_file then return told(results.failed("nothing can be put into that folder")) end
				steps.set_current_operation(add_file({ name = name, content = document.content }, function(added)
					if added.discriminator == "done" then return told(results.success_without_value) end
					-- Somebody can have taken the name since. If they haven't, it's the same again.
					if added.discriminator == "failed" and before ~= name then return try(name) end
					told(added)
				end))
			end))
		end
		try(nil)
		return steps.operation
	end, list_problems = function(told)
		return folder.list(function(listed)
			local none = {}
			--: is(none, List(String))
			if listed.discriminator == "done" then told(results.success(none)) else told(listed) end
		end)
	end }
end
