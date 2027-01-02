-- What the app reads from inside files as properties (search.property): one chain for the index, the search and the columns of folders, so that a value is the same wherever it's
-- shown or found, and the stamp of a file in an index says the same reader in each process. Another kind of file is one more link here.
--
--   file_properties.chain({ pictures, executables, memory }) -> a files.file_search ReadProperties. pictures: image.metadata.image_metadata's `properties`. executables: an executable_files.executable_metadata
--     Both are made by the process that reads: the one for the app's windows can decode images and look for a script's interpreter, the one that keeps indexes can't
--     What the columns of folders show (lengths, dimensions, fonts', models' and avatars' facts) is read the same by both, as a column takes it from either
--   What has width_px and height_px also gets megapixels, their product in millions: the size of an image or a video's frame as one number, for filters and searches
local file_finding = require("files.file_search")
local film_facts = require("video.container_metadata")
local fonts = require("font.properties")
local memories = require("bind.memory")
local programs = require("executable_files.executable_metadata")
local property = require("search.property")
local recognized = require("pdog.content_detection")
local weights = require("model_weights.model_weights")
local avatars = require("model_3d.vrm")

local M = {}

--: Parts = {
--:   pictures = file_finding.PropertyReader,
--:   executables = programs.ExecutableMetadataReader,
--:   memory = memories.Memory,
--: }

local function number_of(all, name)
	--: is(all, List(property.Property)); is(name, String)
	--: returns(Optional(Number))
	for _, one in ipairs(all) do if one.name == name then if one.discriminator == "number" then return one.number else return nil end end end
	return nil
end

local function with_megapixels(others)
	--: is(others, file_finding.PropertyReader)
	--: returns(file_finding.PropertyReader)
	local function read(file, name, told)
		return others.read_properties(file, name, function(got)
			local all = got.discriminator == "done" and got.value or nil
			local width, height = all and number_of(all, "width_px"), all and number_of(all, "height_px")
			if all and width and height then all[#all + 1] = { discriminator = "number", name = "megapixels", number = width * height / 1e6 } end
			told(got)
		end)
	end
	--: is(read, file_finding.ReadPropertiesFunction)
	-- Has to change when `read` returns something else for the same file.
	local own = { reader_version = others.reader_version .. ", megapixels 1", read_properties = read } --: is(own, file_finding.PropertyReader)
	return own
end

function M.chain(o)
	--: is(o, Parts)
	--: returns(file_finding.PropertyReader)
	return with_megapixels(recognized.found_by(o.executables.find_by(weights.find_by(avatars.find_by(fonts.create_property_reader({ memory = o.memory }, film_facts.create_property_reader(o.pictures)))))))
end

return M
