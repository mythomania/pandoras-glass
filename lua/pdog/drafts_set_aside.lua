-- The files of drafts that became files among the person's own, or went to the trash: kept only so that Undo can bring them back
-- (pdog.undoable_actions_for_drafts). Each is in a folder of its own, whose random name also tells whether anything still refers to it.
--: local file_systems = require("files.file_system")

local M = {}

-- set_draft_file_aside(draft_path) -> its path until it's brought back, or nil and why not
-- bring_draft_file_back(set_aside_path, draft_path) -> nil, or why not
-- list_unreferenced_files(saved_session_text) -> the paths of those that no step for Undo in that text can bring back
-- delete_file_set_aside(set_aside_path)
--: DraftsSetAside = {
--:   set_draft_file_aside = Function({ String }, { Optional(String), String }),
--:   bring_draft_file_back = Function({ String, String }, { Optional(String) }),
--:   list_unreferenced_files = Function({ String }, { List(String) }),
--:   delete_file_set_aside = Function({ String }, {}),
--: }

--: DraftsSetAsideDependency = { drafts_set_aside = DraftsSetAside }
--: is_data_type(DraftsSetAsideDependency)

function M.create_drafts_set_aside(file_system, folder_path, generate_random_bytes)
	--: is(file_system, file_systems.FileSystem); is(folder_path, String); is(generate_random_bytes, Function({ Number }, { String }))
	--: returns(DraftsSetAside)
	local function parent_of(path)
		--: is(path, String)
		--: returns(String)
		return path:match("^(.*)/[^/]*$") or path
	end
	return {
		set_draft_file_aside = function(draft_path)
			local own_folder_path = folder_path .. "/" .. generate_random_bytes(8):gsub(".", function(character)
				--: is(character, String)
				return ("%02x"):format(character:byte() or 0)
			end)
			local is_done, why = file_system.create_private_directories(own_folder_path)
			if not is_done then return nil, why or "its folder can't be created" end
			local set_aside_path = own_folder_path .. "/" .. (draft_path:match("[^/]*$") or "")
			is_done, why = file_system.rename_without_replacing(draft_path, set_aside_path)
			if is_done then return set_aside_path, "" end
			file_system.remove_empty_directory(own_folder_path)
			return nil, why or "it can't be moved"
		end,
		bring_draft_file_back = function(set_aside_path, draft_path)
			local is_done, why = file_system.rename_without_replacing(set_aside_path, draft_path)
			if not is_done then return why or "the draft can't be brought back" end
			file_system.remove_empty_directory(parent_of(set_aside_path))
			return nil
		end,
		list_unreferenced_files = function(saved_session_text)
			local unreferenced_paths = {} --: is(unreferenced_paths, List(String))
			for _, folder in ipairs(file_system.list_directory(folder_path) or {}) do
				if not saved_session_text:find(folder.name, 1, true) then
					for _, file in ipairs(file_system.list_directory(folder_path .. "/" .. folder.name) or {}) do unreferenced_paths[#unreferenced_paths + 1] = folder_path .. "/" .. folder.name .. "/" .. file.name end
				end
			end
			return unreferenced_paths
		end,
		delete_file_set_aside = function(set_aside_path)
			file_system.remove_file_or_link(set_aside_path)
			file_system.remove_empty_directory(parent_of(set_aside_path))
		end,
	}
end

return M
