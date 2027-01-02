-- Which files are drafts, and what an unsaved screenshot is called (docs/capture.md). Drafts are the files in one folder of the app's
-- state. An unsaved screenshot is a QOI file there. What people see as its name is a title that isn't taken from the name of its
-- file: it's kept under the persistent key of the file (pdog.persistent_references), so it's known after a restart and wherever the
-- file is.
--
--   create_draft_files(dependencies) -> DraftFiles. All addresses are of files and can have a version.
--     is_draft_address(address), is_screenshot_draft_address(address): whether it's an address of one, whether or not it exists
--     is_existing_draft(address), is_drafts_folder(address)
--     find_shown_name(address, file_name) -> the title of an unsaved screenshot, and file_name for any other file
--     create_png_file_name_of_screenshot(address) -> what a PNG file of an unsaved screenshot is called, from its title
--     set_screenshot_title(address, title)
--     forget_screenshot_titles(is_file_deleted): is_file_deleted(the persistent key of the file)
--     serialize_state() -> what saved_state takes at the next start
--: local disk = require("pdog.disk")
local json = require("web.json")
local resources = require("pdog.resource")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
-- get_persistent_key(address): keeps the file from now on. find_persistent_key(address): nil if it isn't kept.
--: DraftFilesDependencies = {
--:   drafts_folder_path = String,
--:   path_from_address = Function({ String }, { Optional(String) }),
--:   does_file_exist = Function({ String }, { Boolean }),
--:   get_persistent_key = Function({ String }, { String }),
--:   find_persistent_key = Function({ String }, { Optional(String) }),
--:   saved_screenshot_titles = Optional(Json),
--: }
--: is_data_type(DraftFilesDependencies); extends(DraftFilesDependencies, disk.DiskPathFromAddressNeed)
--: DraftFiles = {
--:   is_draft_address = Function({ String }, { Boolean }),
--:   is_screenshot_draft_address = Function({ String }, { Boolean }),
--:   is_existing_draft = Function({ String }, { Boolean }),
--:   is_drafts_folder = Function({ String }, { Boolean }),
--:   find_shown_name = Function({ String, String }, { String }),
--:   create_png_file_name_of_screenshot = Function({ String }, { String }),
--:   set_screenshot_title = Function({ String, String }, {}),
--:   forget_screenshot_titles = Function({ Function({ String }, { Boolean }) }, {}),
--:   serialize_screenshot_titles = Function({}, { Json }),
--: }

--: DraftsFolderAccess = { is_drafts_folder = Function({ String }, { Boolean }) }
--: is_data_type(DraftsFolderAccess); extends(DraftFiles, DraftsFolderAccess)

M.SCREENSHOT_DRAFT_FILE_EXTENSION = ".qoi"
local TITLE_OF_UNKNOWN_SCREENSHOT = "Screenshot"

function M.create_draft_files(dependencies)
	--: is(dependencies, DraftFilesDependencies)
	--: returns(DraftFiles)
	local drafts_folder_path = dependencies.drafts_folder_path
	local titles_by_key = {} --: is(titles_by_key, Map(String, String))
	pcall(function()
		for key, title in pairs(values.expect_fields(dependencies.saved_screenshot_titles)) do titles_by_key[key] = values.expect_text(title) end
	end)

	local function find_draft_path(address)
		--: is(address, String)
		--: returns(Optional(String))
		local path = dependencies.path_from_address(address)
		return path and path:sub(1, #drafts_folder_path + 1) == drafts_folder_path .. "/" and path or nil
	end
	local function is_screenshot_draft_address(address)
		--: is(address, String)
		--: returns(Boolean)
		local path = find_draft_path(address)
		return path ~= nil and path:sub(-#M.SCREENSHOT_DRAFT_FILE_EXTENSION) == M.SCREENSHOT_DRAFT_FILE_EXTENSION
	end

	local function find_shown_name(address, file_name)
		--: is(address, String); is(file_name, String)
		--: returns(String)
		if not is_screenshot_draft_address(address) then return file_name end
		local key = dependencies.find_persistent_key(resources.strip_version(address))
		return key and titles_by_key[key] or TITLE_OF_UNKNOWN_SCREENSHOT
	end

	return {
		is_draft_address = function(address) return find_draft_path(address) ~= nil end,
		is_screenshot_draft_address = is_screenshot_draft_address,
		is_existing_draft = function(address)
			local path = find_draft_path(address)
			return path ~= nil and dependencies.does_file_exist(path)
		end,
		is_drafts_folder = function(address) return dependencies.path_from_address(address) == drafts_folder_path end,
		find_shown_name = find_shown_name,
		create_png_file_name_of_screenshot = function(address)
			local title = find_shown_name(address, ""):gsub("/", " ")
			return (title:match("^(.+)%.[pP][nN][gG]$") or title) .. ".png"
		end,
		set_screenshot_title = function(address, title) titles_by_key[dependencies.get_persistent_key(resources.strip_version(address))] = title end,
		forget_screenshot_titles = function(is_file_deleted)
			for key in pairs(titles_by_key) do if is_file_deleted(key) then titles_by_key[key] = nil end end
		end,
		serialize_screenshot_titles = function()
			local fields = {} --: is(fields, Map(String, Json))
			for key, title in pairs(titles_by_key) do fields[key] = title end
			return { discriminator = "object", fields = fields }
		end,
	}
end

return M
