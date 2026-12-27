-- The pictures that the settings put behind others, for a page. The computer hands over a folder for each, with only that file in it (everything.web_page).
--
--   backgrounds.PREFIX: what a folder is asked for by: this and the name that the page's settings have instead of the path
--   backgrounds.file(side, name, told): in the page: told(the File), or told(nil, why)
local carried = require("web.carried")
local files = require("files.file")
local folder_carried = require("folders.folder_carried")
local folders = require("folders.folder")
local results = require("results")

local M = {}

local PREFIX = "background:"
M.PREFIX = PREFIX

function M.file(side, name, told)
	--: is(side, carried.Side); is(name, String); is(told, Function({ Optional(files.File), String }, {}))
	carried.ask(side, PREFIX .. name, "", "reads", nil, folder_carried.Folder(side), function(there)
		if there.is ~= "done" then return told(nil, results.why(there)) end
		local folder = there.value --: is(folder, folders.Folder)
		folder.list(function(listed)
			if listed.is ~= "done" then return told(nil, results.why(listed)) end
			local entry = listed.value.items[1]
			if entry and entry.is == "file" then told(entry.file, "") else told(nil, "The background picture isn't there.") end
		end)
	end)
end
--: is_function(M.file, { carried.Side, String, Function({ Optional(files.File), String }, {}) }, {})

return M
