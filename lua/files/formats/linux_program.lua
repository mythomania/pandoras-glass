-- Programs and libraries of Linux and other Unix systems (ELF; System V ABI, gABI 4.1, chapters 4 and 5): a Format of lua/files/container_formats.lua. What is behind the end of the
-- program is a part like the others: an AppImage has a file system there.
--
--   linux_program(tools) -> the Format. The parts have these properties: kind: "section" or "appended". name: of a section
local files = require("files.file")
local embedded_parts = require("files.embedded_parts")
local property = require("search.property")
local results = require("results")

local MAGIC, NOTHING_IN_FILE, MOST_BYTES = "\127ELF", 8, 2 ^ 24

local function text_property(name, text)
	--: is(name, String); is(text, String)
	--: returns(property.TextProperty)
	return { discriminator = "text", name = name, text = text }
end

return function(tools)
	--: is(tools, results.EventLoop)
	return embedded_parts({ event_loop = tools, name = "Linux program", is_recognized = function(file, callback)
		return file.read_part({ from_byte = 0, byte_count = 4 }, function(got) if got.discriminator == "done" then callback(results.success(got.value == MAGIC)) else callback(got) end end)
	end, list_embedded_parts = function(steps, file, size, fail, next_)
		steps.set_current_operation(file.read_part({ from_byte = 0, byte_count = 64 }, function(got)
			if got.discriminator ~= "done" then return fail(got) end
			local head = got.value
			local is_64, is_big_endian = head:byte(5) == 2, head:byte(6) == 2
			if head:sub(1, 4) ~= MAGIC or #head < 52 then return fail(results.failed("it isn't a Linux program")) end
			local function number(text, position, count)
				--: is(text, String); is(position, Number); is(count, Number)
				--: returns(Number)
				local value = 0
				for i = 1, count do value = value * 256 + (text:byte(position + (is_big_endian and i or count + 1 - i)) or 0) end
				return value
			end
			local width = is_64 and 8 or 4
			-- e_phoff, e_shoff; then e_flags, e_ehsize, e_phentsize, e_phnum, e_shentsize, e_shnum, e_shstrndx
			local segments_at, sections_at, rest = number(head, 24 + width, width), number(head, 24 + 2 * width, width), 24 + 3 * width + 6
			local segment_bytes, segments, section_bytes, sections, names_index = number(head, rest, 2), number(head, rest + 2, 2), number(head, rest + 4, 2), number(head, rest + 6, 2), number(head, rest + 8, 2)
			local listing, ends_at = { parts = {}, problems = {}, data_losses_on_part_change = {} }, math.max(sections_at + section_bytes * sections, segments_at + segment_bytes * segments, #head) --: is(listing, embedded_parts.EmbeddedPartList)
			local function take(from_byte, count_bytes, properties)
				--: is(from_byte, Number); is(count_bytes, Number)
				--: is(properties, List(property.Property))
				--: returns()
				if from_byte + count_bytes <= size then listing.parts[#listing.parts + 1] = { from_byte = from_byte, byte_count = count_bytes, properties = properties }
				else listing.problems[#listing.problems + 1] = "it's truncated" end
			end
			local function finish()
				if ends_at < size then take(ends_at, size - ends_at, { text_property("kind", "appended") }) end
				next_(listing)
			end
			local function find_sections()
				-- Programs needn't have any.
				if sections == 0 or section_bytes < 24 + 2 * width then return finish() end
				steps.set_current_operation(file.read_part({ from_byte = sections_at, byte_count = section_bytes * sections }, function(table_)
					if table_.discriminator ~= "done" then return fail(table_) end
					local text = table_.value
					-- sh_offset and sh_size follow sh_name, sh_type, sh_flags and sh_addr
					local function place(index)
						--: is(index, Number)
						--: returns(Number, Number, Number, Number)
						local at = section_bytes * index
						return number(text, at + 8 + 2 * width, width), number(text, at + 8 + 3 * width, width), number(text, at + 4, 4), number(text, at, 4)
					end
					local names_at, names_bytes = place(names_index)
					steps.set_current_operation(file.read_part({ from_byte = names_at, byte_count = math.min(names_bytes, MOST_BYTES) }, function(names)
						if names.discriminator ~= "done" then return fail(names) end
						for i = 1, sections - 1 do
							local from, count, kind, name = place(i)
							if kind ~= NOTHING_IN_FILE and kind ~= 0 then
								take(from, count, { text_property("kind", "section"), text_property("name", names.value:match("^[^%z]*", name + 1) or "") })
								ends_at = math.max(ends_at, from + count)
							end
						end
						finish()
					end))
				end))
			end
			if segments == 0 then return find_sections() end
			steps.set_current_operation(file.read_part({ from_byte = segments_at, byte_count = segment_bytes * segments }, function(table_)
				if table_.discriminator ~= "done" then return fail(table_) end
				for i = 0, segments - 1 do
					-- p_offset and p_filesz
					local at = segment_bytes * i
					local from, count = number(table_.value, at + (is_64 and 8 or 4), width), number(table_.value, at + (is_64 and 32 or 16), width)
					ends_at = math.max(ends_at, from + count)
				end
				find_sections()
			end))
		end))
	end })
end
