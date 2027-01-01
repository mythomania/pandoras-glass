-- The part shared by formats whose content is a set of ranges of the file, described by properties instead of paths: a Format of lua/files/container_formats.lua with a read-only Collection.
--
--   parts({ tools, name, recognize, list }) -> the Format. list(steps, file, size, fail, next_): next_(listing): the parts, and what changing the file would destroy. Each Part must lie within
--     the file
local collections = require("files.collection")
local files = require("files.file")
local container_formats = require("files.container_formats")
local property = require("search.property")
local results = require("results")

--: local Running = results.Operation
--: Part = { from_byte = Number, count_bytes = Number, properties = List(property.Property) }
--: Listing = { parts = List(Part), problems = List(String), loses_if_changed = List(results.DataLoss) }
--: Options = { tools = results.EventLoop, name = String, recognize = Function({ files.File, results.ResultCallback(Boolean) }, { Running }), list = Function({ results.OperationSequence, files.File, Number, Function({ results.ErrorResult }, {}), Function({ Listing }, {}) }, {}) }

return function(options)
	--: is(options, Options)
	local tools = options.tools
	--: Known = { outer = files.File, from_byte = Number, count_bytes = Number }
	local known = weak_map() --: is(known, Map(files.File, Known))

	local function file_of(outer, part)
		--: is(outer, files.File)
		--: is(part, Part)
		--: returns(files.File)
		local before = outer.unpacks_before_bytes
		local file = { is_same_as = function(other)
			local own = known[other]
			return own ~= nil and own.from_byte == part.from_byte and own.count_bytes == part.count_bytes and outer.is_same_as(own.outer)
		end, size_bytes = part.count_bytes, changed_at_unix_seconds = nil, is_program = nil, unpacks_before_bytes = before and before + part.from_byte, data_losses_on_change = {}, read = function() error("it's set below") end, read_part = function(range, told)
			local count = math.max(0, math.min(range.count_bytes, part.count_bytes - range.from_byte))
			return outer.read_part({ from_byte = part.from_byte + (count > 0 and range.from_byte or 0), count_bytes = count }, function(got)
				if got.discriminator == "done" and #got.value ~= count then told(results.failed("the file is shorter than expected")) else told(got) end
			end)
		end, list_properties = function(told) return results.deliver_later(tools, told, results.success(part.properties)) end } --: is(file, files.File)
		file.read = function(told) return files.read_whole(file, told) end
		known[file] = { outer = outer, from_byte = part.from_byte, count_bytes = part.count_bytes }
		return file
	end

	return { name = options.name, recognize = options.recognize, look_inside = function(file, told)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(files.find_size(file, function(size)
			if size.discriminator ~= "done" then return told(size) end
			options.list(steps, file, size.value, told, function(listing)
				local all = {}
				--: is(all, List(files.File))
				for i, part in ipairs(listing.parts) do all[i] = file_of(file, part) end
				local function list(list_told)
					--: is(list_told, results.ResultCallback(results.ListPage(files.File)))
					--: returns(Running)
					return results.deliver_later(tools, list_told, results.success_with_list_page(all, nil))
				end
				local collection = { find_items = function(conditions, find_told) return collections.filter(list, conditions, find_told) end, list_property_names = function(names_told) return collections.list_names(list, names_told) end } --: is(collection, collections.Collection)
				local loses = {}
				--: is(loses, List(results.DataLoss))
				for _, one in ipairs(file.data_losses_on_change) do loses[#loses + 1] = one end
				for _, one in ipairs(listing.loses_if_changed) do loses[#loses + 1] = one end
				told(results.success({ discriminator = "files", collection = collection, problems = listing.problems, loses_if_changed = loses }))
			end)
		end))
		return steps.operation
	end }
end
