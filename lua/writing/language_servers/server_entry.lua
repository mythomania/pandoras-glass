-- One language server that this program knows, as everything.starting.code_help finds and starts it. Each is a file beside this one and a line of code_help in everything.declared_settings.
--
-- It's shut in: no network, and of the files only the system's programs and libraries and one folder, all of them for reading. An entry is only here if somebody tried the server so, with real files.
--
--   setting_name: the switch in the settings. people_name: as in "clangd isn't installed"
--   of_languages: whose texts it's for, by the names of writing.languages. language_ids: what it calls the language of a file, by its extension without the dot
--   root_names: a folder with one of these belongs together. Around it, that of a repository counts first
--   needs_root: it's only for folders with one of root_names, and nobody is told that it's missing elsewhere
--   find_start(root, lookup) -> what is started for this folder; nil: it isn't there
--     lookup: find_installed(name) -> the path of a program of this computer, or nil. is_file_there(path): a file. for_processor: "x86_64" or "aarch64"

--: ServerStart = { start_path = String, start_words = List(String) }
--: StartLookup = { find_installed = Function({ String }, { Optional(String) }), is_file_there = Function({ String }, { Boolean }), for_processor = String }
--: ServerEntry = {
--:   setting_name = String,
--:   people_name = String,
--:   of_languages = List(String),
--:   language_ids = Map(String, String),
--:   root_names = List(String),
--:   needs_root = Boolean,
--:   find_start = Function({ String, StartLookup }, { Optional(ServerStart) }),
--: }

local M = {}

-- For an entry whose server is one installed program.
function M.installed(name, words)
	--: is(name, String); is(words, List(String))
	return function(_, lookup)
		--: is(lookup, StartLookup)
		local path = lookup.find_installed(name)
		return path and { start_path = path, start_words = words } or nil
	end
end
--: is_function(M.installed, { String, List(String) }, { Function({ String, StartLookup }, { Optional(ServerStart) }) })

return M
