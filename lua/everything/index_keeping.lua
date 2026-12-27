-- What keeps the indexes of folders up to date, in the process that writes them (finding.keeping, folders.indexed): it lists the folders, reads their texts and hears of changes there, so that the app's
-- own process does none of it. everything/index_start.lua is that process.
--
--   index_keeping(sys) -> filing.serve's `keeping`. sys: companions.lua's Inside
local companions = require("companions")
local finding_indexed = require("finding.indexed")
local folder_indexed = require("folders.indexed")
local keeping = require("finding.keeping")
local metadata = require("picture.metadata.reading")
local png_chunk = require("draw.png_chunk")
local text_files = require("everything.text_files")
local executables = require("executables.reading").new({})
local file_properties = require("everything.file_properties")

return function(sys)
	--: is(sys, companions.Inside)
	local disk = nil --: is(disk, Optional(companions.DiskFolders))
	local tools = { now_ms = sys.now_ms, unix_time = sys.unix_time, wake = sys.wake } --: is(tools, finding_indexed.Tools)
	return keeping.here({ now_ms = sys.now_ms, wake = sys.wake, make = folder_indexed.keeper({ tools = tools, folder_at = function(path)
		local own = disk or sys.disk_folders(true)
		disk = own
		return own.at(path)
	end, read_text = function(bytes)
		if not text_files.is_text(bytes) then return nil, "binary" end
		local text = text_files.read(bytes)
		return text, text and "" or "encoded"
	end, read_properties = file_properties.chain({ pictures = metadata.new({ memory = sys.memory, open = nil, chunk = png_chunk(sys.memory) }).properties, executables = executables, memory = sys.memory }) }) })
end
