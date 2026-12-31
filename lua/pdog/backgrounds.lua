-- The pictures that the settings put behind others, for a page. The computer hands over a folder for each, with only that file in it (pdog.web_page).
--
--   backgrounds.PREFIX: what a folder is asked for by: this and the name that the page's settings have instead of the path
--   backgrounds.file(side, name, told): in the page: told(the File), or told(nil, why)
local carried = require("web.codec")
local files = require("files.file")
local folder_codec = require("folders.folder_codec")
local folders = require("folders.folder")
local results = require("results")

local M = {}

local PREFIX = "background:"
M.PREFIX = PREFIX

function M.file(side, name, told)
	--: is(side, carried.Endpoint); is(name, String); is(told, Function({ Optional(files.File), String }, {}))
	--: returns()
	carried.call_remote_method(side, PREFIX .. name, "", "reads", nil, folder_codec.Folder(side), function(there)
		if there.discriminator ~= "done" then return told(nil, results.error_message_from_result(there)) end
		local folder = there.value --: is(folder, folders.Folder)
		folder.list(function(listed)
			if listed.discriminator ~= "done" then return told(nil, results.error_message_from_result(listed)) end
			local entry = listed.value.items[1]
			if entry and entry.discriminator == "file" then told(entry.file, "") else told(nil, "Background image not found.") end
		end)
	end)
end

return M
