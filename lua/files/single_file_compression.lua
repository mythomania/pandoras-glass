-- The part shared by formats that compress a single content, such as gzip: a Format of lua/files/container_formats.lua.
--
--   one_content({ tools, name, recognize, look }) -> the Format
--     look(steps, file, fail, next_): next_(seen): what the file says about its content, how to read it (start: a Stream of files.decompressed_random_access), and how to replace it. pack: nil if it can't be
--       written. pack() -> { piece(text, told): the packed bytes for it, finish(told): the bytes after the last piece, close(): abandons it }
local files = require("files.file")
local container_formats = require("files.container_formats")
local property = require("search.property")
local property = require("search.property")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: local Running = results.Operation
--: Packer = { piece = Function({ String, results.ResultCallback(String) }, { Running }), finish = Function({ results.ResultCallback(String) }, { Running }), close = Function({}, {}) }
--: Seen = { size_bytes = Optional(Number), changed_at_unix_seconds = Optional(Number), properties = List(property.Property), start = Function({}, { decompressed_random_access.Stream }), pack = Optional(Function({}, { Packer })) }
--: Look = Function({ results.OperationSequence, files.File, Function({ results.ErrorResult }, {}), Function({ Seen }, {}) }, {})
--: Options = { tools = results.EventLoop, name = String, recognize = Function({ files.File, results.ResultCallback(Boolean) }, { Running }), look = Function({ results.OperationSequence, files.File, Function({ results.ErrorResult }, {}), Function({ Seen }, {}) }, {}) }

local function new(options)
	--: is(options, Options)
	--: returns(container_formats.Format)
	local tools = options.tools
	-- The surrounding file of each content. Contents are the same file if those are.
	local outer_of = weak_map() --: is(outer_of, Map(files.File, files.File))

	local content_of
	function content_of(outer, seen)
		--: is(outer, files.File)
		--: is(seen, Seen)
		--: returns(files.File)
		local read_part = decompressed_random_access.reader(tools, seen.start, seen.size_bytes)
		local outer_replace, outer_in_pieces, pack = outer.replace, outer.replace_in_pieces, seen.pack
		local content = { is_same_as = function(other)
			local other_outer = outer_of[other]
			return other_outer ~= nil and outer.is_same_as(other_outer)
		end, size_bytes = seen.size_bytes, changed_at_unix_seconds = seen.changed_at_unix_seconds, is_program = nil, unpacks_before_bytes = outer.unpacks_before_bytes or 0, data_losses_on_change = outer.data_losses_on_change,
			read_part = read_part, read = function() error("it's set below") end } --: is(content, files.File)
		outer_of[content] = outer
		content.read = function(told) return files.read_whole(content, told) end
		if #seen.properties > 0 then content.list_properties = function(told) return results.deliver_later(tools, told, results.success(seen.properties)) end end
		local function replaced(steps, told)
			--: is(steps, results.OperationSequence)
			--: is(told, results.ResultCallback(files.File))
			--: returns(results.ResultCallback(files.File))
			return function(result)
				--: is(result, results.Result(files.File))
				if result.discriminator ~= "done" then return told(result) end
				local new = result.value
				options.look(steps, new, function(trouble) told({ discriminator = "unclear", error_message = "it was written, but can't be read back: " .. results.error_message_from_result(trouble) }) end, function(now) told(results.success(content_of(new, now))) end)
			end
		end
		if pack and (outer_replace or outer_in_pieces) then
			local pieces = outer_in_pieces ~= nil and not outer.is_size_needed_first
			if outer_in_pieces and pieces then
				content.is_size_needed_first = false
				content.replace_in_pieces = function(coming, told)
					local steps = results.create_operation_sequence()
					steps.set_current_operation(outer_in_pieces({ size_bytes = nil }, function(begun)
						if begun.discriminator ~= "done" then return told(begun) end
						local writing, packer, came = begun.value, pack(), 0
						local own_writing = { write = function(text, wrote)
							local own = results.create_operation_sequence()
							came = came + #text
							own.set_current_operation(packer.piece(text, function(packed) if packed.discriminator == "done" then own.set_current_operation(writing.write(packed.value, wrote)) else wrote(packed) end end))
							return own.operation
						end, finish = function(finished)
							if coming.size_bytes and came ~= coming.size_bytes then return results.deliver_later(tools, finished, results.failed(("received %.0f bytes instead of %.0f"):format(came, coming.size_bytes))) end
							local own = results.create_operation_sequence_with_progress()
							own.set_current_operation(packer.finish(function(packed)
								if packed.discriminator ~= "done" then return finished(packed) end
								own.set_current_operation(writing.write(packed.value, function(written)
									if written.discriminator ~= "done" then return finished(written) end
									own.set_current_operation(writing.finish(replaced(own, finished)))
								end))
							end))
							return own.operation
						end, cancel = function(gone)
							packer.close()
							return writing.cancel(gone)
						end } --: is(own_writing, files.Writing)
						told(results.success(own_writing))
					end))
					return steps.operation
				end
			end
			content.replace = function(text, told)
				local in_pieces = content.replace_in_pieces
				if in_pieces then return files.write_whole(function(begun) return in_pieces({ size_bytes = #text }, begun) end, text, files.PIECE, told) end
				local steps, packer = results.create_operation_sequence_with_progress(), pack()
				steps.set_current_operation(packer.piece(text, function(first)
					if first.discriminator ~= "done" then return told(first) end
					steps.set_current_operation(packer.finish(function(last)
						if last.discriminator ~= "done" then return told(last) end
						local all = first.value .. last.value
						if outer_replace then return steps.set_current_operation(outer_replace(all, replaced(steps, told))) end
						if outer_in_pieces then steps.set_current_operation(files.write_whole(function(begun) return outer_in_pieces({ size_bytes = #all }, begun) end, all, files.PIECE, replaced(steps, told))) end
					end))
				end))
				return steps.operation
			end
		end
		return content
	end

	return { name = options.name, recognize = options.recognize, look_inside = function(file, told)
		local steps = results.create_operation_sequence()
		options.look(steps, file, told, function(seen)
			local found = { discriminator = "one content", file = content_of(file, seen) } --: is(found, container_formats.Inside)
			told(results.success(found))
		end)
		return steps.operation
	end }
end

return new
