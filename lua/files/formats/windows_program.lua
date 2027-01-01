-- Programs and libraries of Windows (PE, "PE Format" of learn.microsoft.com): a Format of lua/files/container_formats.lua. What is behind the end of the program is a part like the others,
-- and so are the archives of installers, for which there are formats of their own.
--
--   windows_program(tools) -> the Format. The parts have these properties:
--     kind: "section", "resource", "signature" or "appended". name: of a section, or of a resource, where a number is written as "#1". type: of a resource: a name such as
--       "icon", "version" or "manifest", or a number. language: of a resource, as Windows numbers them
local files = require("files.file")
local embedded_parts = require("files.embedded_parts")
local property = require("search.property")
local results = require("results")
local utf8 = require("unicode.utf8")

-- "Resource Types" of learn.microsoft.com
local TYPES = { [1] = "cursor", [2] = "bitmap", [3] = "icon", [4] = "menu", [5] = "dialog", [6] = "strings", [7] = "font directory", [8] = "font", [9] = "accelerators", [10] = "data", [11] = "messages", [12] = "cursor group",
	[14] = "icon group", [16] = "version", [17] = "dialog included", [19] = "plug and play", [20] = "VxD", [21] = "animated cursor", [22] = "animated icon", [23] = "HTML", [24] = "manifest" }
--: is(TYPES, Map(Number, String))
local SECTION_BYTES, MOST_SECTIONS, MOST_RESOURCES = 40, 96, 100000
-- All tables of the resources lie at their beginning. More than that has nobody.
local MOST_TABLES = 2 ^ 25

local function number(text, position, count)
	--: is(text, String); is(position, Number); is(count, Number)
	--: returns(Number)
	local value = 0
	for i = count, 1, -1 do value = value * 256 + (text:byte(position + i) or 0) end
	return value
end
local function text_property(name, text)
	--: is(name, String); is(text, String)
	--: returns(property.TextProperty)
	return { discriminator = "text", name = name, text = text }
end

--: Section = { address = Number, from_byte = Number, count_bytes = Number }

return function(tools)
	--: is(tools, results.EventLoop)
	local HEAD = 65536
	-- The PE header and what follows it, or "".
	local function pe_of(text)
		--: is(text, String)
		--: returns(String)
		-- All linkers put it right behind the first head. What is further away isn't looked for.
		local position = number(text, 60, 4)
		if text:sub(1, 2) ~= "MZ" or text:sub(position + 1, position + 4) ~= "PE\0\0" then return "" end
		return text:sub(position + 1)
	end

	-- The resources: a tree of types, names and languages. next_(problem)
	local function find_resources(steps, file, table_at, table_bytes, sections, take, next_)
		--: is(steps, results.OperationSequence)
		--: is(file, files.File)
		--: is(table_at, Number); is(table_bytes, Number)
		--: is(sections, List(Section))
		--: is(take, Function({ Number, Number, List(property.Property) }, {}))
		--: is(next_, Function({ Optional(results.ErrorResult), Optional(String) }, {}))
		--: returns()
		steps.set_current_operation(file.read_part({ from_byte = table_at, byte_count = table_bytes }, function(got)
			if got.discriminator ~= "done" then return next_(got, nil) end
			local text, count, problem = got.value, 0, nil
			--: is(problem, Optional(String))
			local function name_of(id)
				--: is(id, Number)
				--: returns(String)
				if id < 2 ^ 31 then return "#" .. ("%d"):format(id) end
				local at = id - 2 ^ 31
				-- UTF-16, where a pair stands for what is above U+FFFF. Halves of one mean nothing.
				local all, first = {}, nil
				--: is(all, List(String)); is(first, Optional(Number))
				for i = 1, number(text, at, 2) do
					local unit = number(text, at + 2 * i, 2)
					if unit >= 0xD800 and unit < 0xDC00 then first = unit
					elseif unit >= 0xDC00 and unit < 0xE000 then
						all[#all + 1] = utf8.encode_code_point(first and 0x10000 + (first - 0xD800) * 1024 + unit - 0xDC00 or 0xFFFD)
						first = nil
					else all[#all + 1] = utf8.encode_code_point(unit) end
				end
				return table.concat(all)
			end
			local function look(at, level, properties)
				--: is(at, Number); is(level, Number)
				--: is(properties, List(property.Property))
				--: returns()
				-- The tables of strangers can lead back to themselves, but no deeper than this.
				for i = 0, number(text, at + 12, 2) + number(text, at + 14, 2) - 1 do
					local id, to = number(text, at + 16 + 8 * i, 4), number(text, at + 20 + 8 * i, 4)
					local own = {}
					--: is(own, List(property.Property))
					for k, one in ipairs(properties) do own[k] = one end
					if level == 1 then own[#own + 1] = text_property("type", TYPES[id] or name_of(id))
					elseif level == 2 then own[#own + 1] = text_property("name", name_of(id))
					else own[#own + 1] = { discriminator = "number", name = "language", number = id } end
					count = count + 1
					if count > MOST_RESOURCES or at + 24 + 8 * i > #text then
						problem = "some of its resources can't be found"
						return
					end
					if to >= 2 ^ 31 then
						if level < 3 then look(to - 2 ^ 31, level + 1, own) else problem = "some of its resources can't be found" end
					else
						local address, bytes, is_found = number(text, to, 4), number(text, to + 4, 4), false
						for _, section in ipairs(sections) do
							if not is_found and address >= section.address and address + bytes <= section.address + section.count_bytes then
								is_found = true
								take(section.from_byte + address - section.address, bytes, own)
							end
						end
						if not is_found then problem = "some of its resources can't be found" end
					end
				end
			end
			look(0, 1, { text_property("kind", "resource") })
			next_(nil, problem)
		end))
	end

	return embedded_parts({ event_loop = tools, name = "Windows program", is_recognized = function(file, callback)
		return file.read_part({ from_byte = 0, byte_count = HEAD }, function(got) if got.discriminator == "done" then callback(results.success(pe_of(got.value) ~= "")) else callback(got) end end)
	end, list_embedded_parts = function(steps, file, size, fail, next_)
		steps.set_current_operation(file.read_part({ from_byte = 0, byte_count = HEAD }, function(got)
			if got.discriminator ~= "done" then return fail(got) end
			local head = pe_of(got.value)
			if head == "" then return fail(results.failed("it isn't a Windows program")) end
			local listing = { parts = {}, problems = {}, data_losses_on_part_change = {} } --: is(listing, embedded_parts.EmbeddedPartList)
			local function take(from_byte, count_bytes, properties)
				--: is(from_byte, Number); is(count_bytes, Number)
				--: is(properties, List(property.Property))
				--: returns()
				if from_byte + count_bytes <= size then listing.parts[#listing.parts + 1] = { from_byte = from_byte, byte_count = count_bytes, properties = properties }
				else listing.problems[#listing.problems + 1] = "it's truncated" end
			end
			-- The COFF head has 20 bytes behind the four of the signature. 0x20b: 64 bits, where the head behind that is longer
			local count, options_bytes = number(head, 6, 2), number(head, 20, 2)
			local tables = 24 + (number(head, 24, 2) == 0x20b and 112 or 96)
			local tables_count = number(head, tables - 4, 4)
			local sections, ends_at = {}, number(head, 24 + 60, 4)
			--: is(sections, List(Section))
			for i = 0, math.min(count, MOST_SECTIONS) - 1 do
				local position = 24 + options_bytes + SECTION_BYTES * i
				local address, bytes, from = number(head, position + 12, 4), number(head, position + 16, 4), number(head, position + 20, 4)
				if bytes > 0 and from > 0 then
					sections[#sections + 1] = { address = address, from_byte = from, count_bytes = bytes }
					take(from, bytes, { text_property("kind", "section"), text_property("name", head:sub(position + 1, position + 8):match("^[^%z]*") or "") })
					ends_at = math.max(ends_at, from + bytes)
				end
			end
			-- The place of the signatures is the only one that is told as it is in the file.
			local signed_at, signed_bytes = tables_count > 4 and number(head, tables + 32, 4) or 0, tables_count > 4 and number(head, tables + 36, 4) or 0
			if signed_at > 0 and signed_bytes > 0 then
				take(signed_at, signed_bytes, { text_property("kind", "signature") })
				listing.data_losses_on_part_change[1] = { lost_item_description = "its signature", reason = "it only applies to the current content" }
			end
			local appended_to = signed_bytes > 0 and signed_at >= ends_at and signed_at or size
			if appended_to > ends_at then take(ends_at, appended_to - ends_at, { text_property("kind", "appended") }) end
			if signed_bytes > 0 and signed_at + signed_bytes < size and signed_at >= ends_at then take(signed_at + signed_bytes, size - signed_at - signed_bytes, { text_property("kind", "appended") }) end
			local address, bytes = tables_count > 2 and number(head, tables + 16, 4) or 0, tables_count > 2 and number(head, tables + 20, 4) or 0
			for _, section in ipairs(sections) do
				if bytes > 0 and address >= section.address and address < section.address + section.count_bytes then
					local from = address - section.address
					return find_resources(steps, file, section.from_byte + from, math.min(section.count_bytes - from, MOST_TABLES), sections, take, function(trouble, problem)
						if trouble then return fail(trouble) end
						listing.problems[#listing.problems + 1] = problem
						next_(listing)
					end)
				end
			end
			next_(listing)
		end))
	end })
end
