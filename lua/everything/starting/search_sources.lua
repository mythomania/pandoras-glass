-- Sources of the search window that both this computer's own one and pages have.
--
--   search_sources({ sys, zone }) -> readings() -> a list of everything.sources' Sources; notes(o) -> the same, for notes and tasks
local abilities = require("computer.abilities")
local boards = require("boards.reader")
local looking = require("everything.looking")
local note_files = require("everything.note_files")
local notes_source = require("everything.notes_source")
local searched = require("everything.sources")
local shipped = require("everything.shipped")
local zones = require("times.zones")

--: Options = { sys = abilities.Computer, zone = zones.Zone }

--: SearchSources = { readings = Function({}, { List(searched.Source) }), notes = Function({ NoteOptions }, { List(searched.Source) }) }
--: NoteOptions = {
--:   folders = Function({}, { List(note_files.Folder) }),
--:   look = looking.Look,
--:   has_texts = Function({ String }, { Boolean }),
--:   path_of = Function({ String }, { Optional(String) }),
--:   read = notes_source.Read,
--:   open = Function({ String, String }, {}),
--: }

return function(o_)
	--: is(o_, Options)
	local sys, zone = o_.sys, o_.zone
	-- Each reading is loaded when a text is first read by it.
	local function reading_sources()
		local out = {}
		for _, one in ipairs({ { id = "calculator", load = function() return require("readings.calculation").reading end }, { id = "units", load = function() return require("readings.units").reading end } }) do
			local said = shipped.sources[one.id]
			if said then out[#out + 1] = searched.of_reading(one.id, said.label, said.scope, one.load) end
		end
		return out
	end
	-- Notes are files, found as files are; no notebook is opened (everything.note_files says why). o: as everything.notes_source has it, without what it's called
	local function note_sources(o)
		--: is(o, NoteOptions)
		local out, notes, tasks, tools = {}, shipped.sources.notes, shipped.sources.tasks, { now_ms = sys.now_ms, unix_time = sys.unix_time, wake = sys.wake, random = sys.random } --: is(out, List(searched.Source)); is(tools, boards.Tools)
		if notes then out[#out + 1] = notes_source.new({ id = "notes", label = notes.label, scope = notes.scope, folders = o.folders, look = o.look, has_texts = o.has_texts, path_of = o.path_of, read = o.read, open = o.open }) end
		if tasks then
			local tasks_of = note_files.tasks(tools, require("notes.day_names").clock(sys.unix_time, zone.offset_seconds), require("boards.canvas").reader(tools))
			out[#out + 1] = require("everything.task_source")({ id = "tasks", label = tasks.label, scope = tasks.scope, folders = o.folders, look = o.look, path_of = o.path_of, read = o.read, open = o.open, tasks_of = tasks_of })
		end
		return out
	end
	local out = { readings = reading_sources, notes = note_sources } --: is(out, SearchSources)
	return out
end
