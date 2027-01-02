-- Sources of the search window that both this computer's own one and pages have.
--
--   search_sources(event_loop, get_current_unix_seconds, generate_random_bytes, time_zone) -> readings() -> a list of pdog.palette_sources' Sources; notes(o) -> the same, for notes and tasks
local boards = require("boards.reader")
local looking = require("pdog.open_folder_search")
local note_files = require("pdog.note_files")
local notes_source = require("pdog.notes_source")
local results = require("results")
local searched = require("pdog.palette_sources")
local shipped = require("pdog.default_configuration")
local zones = require("times.time_zones")

--: SearchSources = { readings = Function({}, { List(searched.Source) }), notes = Function({ NoteOptions }, { List(searched.Source) }) }
--: NoteOptions = {
--:   folders = Function({}, { List(note_files.Folder) }),
--:   look = looking.Look,
--:   has_texts = Function({ String }, { Boolean }),
--:   path_of = Function({ String }, { Optional(String) }),
--:   read = notes_source.Read,
--:   open = Function({ String, String }, {}),
--: }
--: is_data_type(NoteOptions)

return function(event_loop, get_current_unix_seconds, generate_random_bytes, time_zone)
	--: is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(generate_random_bytes, Function({ Number }, { String })); is(time_zone, zones.TimeZone)
	-- Each reading is loaded when a text is first read by it.
	local function reading_sources()
		local out = {}
		for _, one in ipairs({ { id = "calculator", load = function() return require("query_answers.calculation").answer_provider end }, { id = "units", load = function() return require("query_answers.units").answer_provider end } }) do
			local said = shipped.sources[one.id]
			if said then out[#out + 1] = searched.of_reading(one.id, said.label, said.scope, one.load) end
		end
		return out
	end
	-- Notes are files, found as files are; no notebook is opened (pdog.note_files says why). o: as pdog.notes_source has it, without what it's called
	local function note_sources(o)
		--: is(o, NoteOptions)
		--: returns(List(searched.Source))
		local out, notes, tasks, tools = {}, shipped.sources.notes, shipped.sources.tasks, { now_ms = event_loop.now_ms, now_unix_seconds = get_current_unix_seconds, schedule = event_loop.schedule, random_bytes = generate_random_bytes } --: is(out, List(searched.Source)); is(tools, boards.BoardReaderDependencies)
		if notes then out[#out + 1] = notes_source.new({ id = "notes", label = notes.label, scope = notes.scope, folders = o.folders, look = o.look, has_texts = o.has_texts, path_of = o.path_of, read = o.read, open = o.open }) end
		if tasks then
			local clock, canvas_codec, html_serializer = require("notes.day_names").clock(get_current_unix_seconds, time_zone.get_offset_seconds), require("boards.canvas").reader(tools), require("pdog.startup.html_serializer").create_html_serializer()
			local tasks_of = note_files.tasks(function(notebook_kind) return require("pdog.startup.notebook_notations").create_notebook_notation(notebook_kind, html_serializer, tools, clock, canvas_codec) end)
			out[#out + 1] = require("pdog.task_source")({ id = "tasks", label = tasks.label, scope = tasks.scope, folders = o.folders, look = o.look, path_of = o.path_of, read = o.read, open = o.open, tasks_of = tasks_of })
		end
		return out
	end
	local out = { readings = reading_sources, notes = note_sources } --: is(out, SearchSources)
	return out
end
