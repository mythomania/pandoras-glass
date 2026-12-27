-- Sources of the search window that both this computer's own one and pages have.
--
--   search_sources({ sys, shipped, zone }) -> readings() -> a list of everything.sources' Sources; notes(o) -> the same, for notes and tasks
return function(o_)
	local sys, shipped, zone = o_.sys, o_.shipped, o_.zone
	-- Each reading is loaded when a text is first read by it.
	local function reading_sources()
		local searched, out = require("everything.sources"), {}
		for _, one in ipairs({ { id = "calculator", load = function() return require("readings.calculation").reading end }, { id = "units", load = function() return require("readings.units").reading end } }) do
			local said = shipped.sources[one.id]
			if said then out[#out + 1] = searched.of_reading(one.id, said.label, said.scope, one.load) end
		end
		return out
	end
	-- Notes are files, found as files are; no notebook is opened (everything.note_files says why). o: as everything.notes_source has it, without what it's called
	local function note_sources(o)
		local out, notes, tasks, tools = {}, shipped.sources.notes, shipped.sources.tasks, { now_ms = sys.now_ms, wake = sys.wake }
		if notes then out[#out + 1] = require("everything.notes_source").new({ id = "notes", label = notes.label, scope = notes.scope, folders = o.folders, look = o.look, has_texts = o.has_texts, path_of = o.path_of, read = o.read, open = o.open }) end
		if tasks then
			local tasks_of = require("everything.note_files").tasks(tools, require("notes.day_names").clock(sys.unix_time, zone.offset_seconds), require("boards.canvas").reader(tools))
			out[#out + 1] = require("everything.task_source")({ id = "tasks", label = tasks.label, scope = tasks.scope, folders = o.folders, look = o.look, path_of = o.path_of, read = o.read, open = o.open, tasks_of = tasks_of })
		end
		return out
	end
	return { readings = reading_sources, notes = note_sources }
end
