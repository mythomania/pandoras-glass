-- What is inside a file, such as an archive, according to a format. One file can have several formats: an installer can be a program and an
-- archive. Nothing is read until somebody asks for it.
--
-- If the outer file can be replaced, its content can be changed, which replaces the outer file. Otherwise, the functions for that are nil.
-- InnerContent stays valid after its own changes. If others change the outer file, all its functions fail, and read_inner_content has to be
-- called with the new File. Changes are carried out one at a time.
local collections = require("files.collection")
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: local Operation = results.Operation
-- A file without a name, such as the decompressed content of a gzip file.
--: SingleFileContent = { discriminator = "one content", file = files.File }
-- problems: For the user: what the folder can't represent, such as a name that leads out of the archive.
-- data_losses_on_inner_change: What adding or removing something destroys, such as the signature of the archive.
--: FolderContent = { discriminator = "folder", folder = folders.Folder, problems = List(String), data_losses_on_inner_change = List(results.DataLoss) }
-- Parts without a hierarchy, described by properties.
--: CollectionContent = { discriminator = "files", collection = collections.Collection, problems = List(String), data_losses_on_inner_change = List(results.DataLoss) }
--: InnerContent = OneOf(SingleFileContent, FolderContent, CollectionContent)
-- is_recognized(file, callback): Returns whether the file looks like this format. It can still be damaged. Only reads a little.
-- read_inner_content(file, callback): Fails if the file doesn't have this format or is damaged.
local ContainerFormat = {} --: is_interface(ContainerFormat)
ContainerFormat.name = {} --: is_interface_field(ContainerFormat.name, String)
function ContainerFormat.is_recognized(container_file, on_container_format_is_recognized_result)
	--: is(container_file, files.File)
	--: is(on_container_format_is_recognized_result, results.ResultCallback(Boolean))
	--: returns(Operation)
end
function ContainerFormat.read_inner_content(container_file, on_container_format_read_inner_content_result)
	--: is(container_file, files.File)
	--: is(on_container_format_read_inner_content_result, results.ResultCallback(InnerContent))
	--: returns(Operation)
end

-- Calls back with the formats that recognize the file, in the order of the list.
function M.find_formats(formats, file, callback)
	--: is(formats, List(ContainerFormat))
	--: is(file, files.File)
	--: is(callback, results.ResultCallback(List(ContainerFormat)))
	--: returns(Operation)
	local operation_sequence, recognized_formats, index = results.create_operation_sequence(), {}, 0
	--: is(recognized_formats, List(ContainerFormat))
	local function check_next_format()
		--: returns()
		index = index + 1
		local format = formats[index]
		if not format then return callback(results.success(recognized_formats)) end
		operation_sequence.set_current_operation(format.is_recognized(file, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			if result.value then recognized_formats[#recognized_formats + 1] = format end
			check_next_format()
		end))
	end
	if #formats > 0 then
		check_next_format()
		return operation_sequence.operation
	end
	-- The callback must not be called before this function has returned.
	return file.read_part({ from_byte = 0, byte_count = 1 }, function() callback(results.success(recognized_formats)) end)
end

M.ContainerFormat = ContainerFormat
M.container_formats_interface_function_effects = {
	[ContainerFormat.is_recognized] = { changes_nothing_observable = true },
	[ContainerFormat.read_inner_content] = { changes_nothing_observable = true },
}
--: is(M.container_formats_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
