-- The folders that the person named as notebooks, by path. Nothing looks for notebooks by itself.
--
--   notebooks(file_system, app_settings, has_search_index) -> folders() -> a list of { path, name, kind, days }; has(path); set(path, is_one) -> nil, or why it isn't saved; has_texts(path): whether what is written in it can be searched
local file_systems = require("files.file_system")
local note_files = require("pdog.note_files")
local own_settings = require("pdog.settings")
local programs = require("pdog.program")

--: Notebooks = { folders = Function({}, { List(note_files.Folder) }), has = Function({ String }, { Boolean }), set = Function({ String, Boolean }, { Optional(String) }), has_texts = Function({ String }, { Boolean }) }
--: extends(Notebooks, programs.Notebooks)

return function(file_system, app_settings, has_search_index)
	--: is(file_system, file_systems.FileSystem); is(app_settings, own_settings.Settings); is(has_search_index, Function({ String }, { Boolean }))
	-- journal_…: of a graph of Logseq, how it calls the pages of days (pdog.note_files), read from its settings when the folder is named.
	-- format: "obsidian" for Markdown files, which is what one without it is, "logseq" or "org". It's found out when the folder is named, and the person can correct it there.
	local function notebook_folders()
		local own, out = app_settings.now().notebooks, {} --: is(out, List(note_files.Folder))
		for _, path in ipairs(own.names) do
			local one = own.get_table(path)
			local title, file, folder = one.journal_title_format.value, one.journal_file_name_format.value, one.journal_folder.value
			local format = one.format.value
			local kind = format == "logseq" and "logseq" or format == "org" and "org" or "obsidian"
			local made = { path = path, name = path:match("([^/]+)/*$") or path, kind = kind, days = title and file and folder and { title = title, file = file, folder = folder } or nil } --: is(made, note_files.Folder)
			out[#out + 1] = made
		end
		table.sort(out, function(a, b) return a.path < b.path end)
		return out
	end
	-- A graph of Logseq has its settings in "logseq"; files of Org are told by their names, if no Markdown is beside them.
	local function notebook_kind(path)
		if file_system.find_file_type(path .. "/logseq/config.edn") or file_system.find_file_type(path .. "/logseq/pages-metadata.edn") then return "logseq" end
		local has_org, has_markdown = false, false
		for _, one in ipairs(file_system.list_directory(path) or {}) do
			local name = one.name
			if name:lower():match("%.org$") then has_org = true elseif name:lower():match("%.md$") then has_markdown = true end
		end
		return has_org and not has_markdown and "org" or "obsidian"
	end
	local made = { folders = notebook_folders, has = function(path)
		for _, one in ipairs(notebook_folders()) do if one.path == path then return true end end
		return false
	end, set = function(path, is_one)
		local notebooks = app_settings.now().notebooks
		if not is_one then return app_settings.change({ notebooks.create_remove_change(path) }) end
		local one, kind = notebooks.get_table(path), notebook_kind(path)
		local changes = { one.format.create_change(kind) }
		if kind == "logseq" then
			local said = require("notes.logseq").settings(file_system.read_file(path .. "/logseq/config.edn") or "")
			changes[2], changes[3], changes[4] = one.journal_title_format.create_change(said.title_format), one.journal_file_name_format.create_change(said.file_format), one.journal_folder.create_change(said.journals)
		end
		return app_settings.change(changes)
	end, has_texts = function(path) return has_search_index(path) end } --: is(made, Notebooks)
	return made
end
