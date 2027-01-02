-- The language servers that the app can start (pdog.startup.code_help). Each has a file in this folder and a setting in code_help of
-- pdog.settings_schema.
--
-- A server is sandboxed: it has no network, and can only read the system's programs and libraries and one folder. Only add a server after
-- trying it that way with real files.

--: ServerStart = { program_path = String, arguments = List(String) }
-- find_installed(name): Returns the path of an installed program, or nil. processor_architecture: "x86_64" or "aarch64".
--: ServerStartContext = { find_installed = Function({ String }, { Optional(String) }), is_existing_file = Function({ String }, { Boolean }), processor_architecture = String }
--: is_data_type(ServerStartContext)
-- setting_name: The setting that enables it. display_name: As in "clangd isn't installed". language_names: As in writing.languages.
-- language_id_by_extension: The language IDs of the protocol, by file extension without the dot.
-- root_marker_paths: Files in the root folder of a project. The server is started for the nearest folder above the file that has one of
-- them.
-- requires_root_marker: Only use the server if there is such a folder. Otherwise, the folder of a Git repository around the file takes
-- precedence, and without either, the server is started for the folder of the file.
-- find_start(root, context): Returns how to start the server for this folder, or nil if it isn't installed.
--: ServerEntry = {
--:   setting_name = String,
--:   display_name = String,
--:   language_names = List(String),
--:   language_id_by_extension = Map(String, String),
--:   root_marker_paths = List(String),
--:   requires_root_marker = Boolean,
--:   find_start = Function({ String, ServerStartContext }, { Optional(ServerStart) }),
--: }
--: is_data_type(ServerEntry)

local M = {}

-- Returns find_start for a server that is one installed program.
function M.find_installed_server(program_name, arguments)
	--: is(program_name, String); is(arguments, List(String))
	--: returns(Function({ String, ServerStartContext }, { Optional(ServerStart) }))
	return function(_, context)
		--: is(context, ServerStartContext)
		local program_path = context.find_installed(program_name)
		return program_path and { program_path = program_path, arguments = arguments } or nil
	end
end

return M
