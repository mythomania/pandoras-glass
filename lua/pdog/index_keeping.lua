-- What keeps the indexes of folders up to date, in the process that writes them (search.index_maintenance, folders.folder_index): it lists the folders, reads their texts and hears of changes there, so that the app's
-- own process does none of it. pdog/index_start.lua is that process.
--
--   index_keeping(sys) -> filing.serve's `keeping`. sys: worker_process.lua's Inside
local worker_processes = require("worker_process")
local finding_indexed = require("search.indexed_source")
local folder_indexed = require("folders.folder_index")
local keeping = require("search.index_maintenance")
local metadata = require("image.metadata.image_metadata")
local png_chunks = require("draw.png_chunk")
local text_files = require("pdog.text_files")
local executables = require("executable_files.executable_metadata").new({})
local file_properties = require("pdog.file_properties")

return function(sys)
	--: is(sys, worker_processes.WorkerContext)
	local disk = nil --: is(disk, Optional(worker_processes.DiskFolders))
	local tools = { now_ms = sys.now_ms, now_unix_seconds = sys.now_unix_seconds, schedule = sys.schedule } --: is(tools, finding_indexed.EventLoopWithUnixTime)
	return keeping.create_server({ now_ms = sys.now_ms, schedule = sys.schedule, create_index_maintainer = folder_indexed.create_index_maintainer({ dependencies = tools, get_folder = function(path)
		local own = disk or sys.create_disk_folders(true)
		disk = own
		return own.get_folder(path)
	end, read_text = function(bytes)
		if not text_files.is_text(bytes) then return nil, "binary" end
		local text = text_files.read(bytes)
		return text, text and "" or "encoded"
	end, read_properties = file_properties.chain({ pictures = metadata.create_metadata_reader({ memory = sys.memory, open = nil, create_png_chunk = png_chunks.create_encoder(sys.memory).encode_chunk }).property_reader, executables = executables, memory = sys.memory }) }) })
end
