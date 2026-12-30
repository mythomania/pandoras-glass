-- What a locked process does with an SVG file: it answers the questions of image.sandboxed_image_decoder, so that image.image can ask it instead. There are no pixels in the file: any part can be asked for in any size.
--
-- It has no C library at all: what it can't make itself, texts as outlines and the pixels of pictures in the file, it asks for, and is started again with the answer (svg.resolved_svg).
--
--   "about" wide, high, is_small -> size, 0, 0, size of what it wants, the finest step. Written: what is in it, as image.sandboxed_image_decoder writes it, and what it wants. The finest step: 0 is the size that the
--     file names, and each one below is twice as large
--   "piece" number, x, y, w, h, to_w, to_h, how: as image.sandboxed_image_decoder has it
--   "enlarge" wide, high: from now on x, y, w and h of a piece count pixels of the whole at this size, not at the one that "about" said
--   "rows" from, count -> bytes. Written: blue, green, red, alpha
local child = require("sandboxed_process.child")
local markup = require("svg.markup")
local memories = require("bind.memory")
local painting = require("svg.scene_painter")
local prepared = require("svg.resolved_svg")
local scenes = require("svg.scene")
local texts = require("svg.text_layout")

--: System = { input_file = Optional(child.InputFile), readable_files = List(child.ReadableFile), shared_memory = child.SharedMemoryWriter, memory = memories.Memory, now_ms = Function({}, { Number }) }

local floor, max, min = math.floor, math.max, math.min

-- A file that is larger has something else in it than drawings, and more pixels at once would need more memory than there is.
local MOST_BYTES, PIXELS = 2 ^ 26, 2 ^ 19
-- 512 times as large as the file says: what is a pixel then fills a tile.
local FINEST = -9
local DEEP = 257

return function(sys)
	--: is(sys, System)
	local memory, shared_memory, film = sys.memory, sys.shared_memory, sys.input_file
	local function read_all()
		--: returns(String)
		if not film then error("there is no file", 0) end
		local parts, at, room = {}, 0, memory.Bytes(2 ^ 16) --: is(parts, List(String))
		while true do
			local got = film.read(at, room)
			if not got then error("the file can't be read", 0) end
			if got == 0 then break end
			at, parts[#parts + 1] = at + got, room:text(0, got)
			if at > 8 * MOST_BYTES then error("it's too large", 0) end
		end
		return table.concat(parts)
	end

	return function()
		local scene, painter, piece, is_incomplete = nil, nil, nil, false --: is(scene, Optional(scenes.Scene)); is(painter, Optional(painting.Painter)); is(piece, Optional(List(Number)))
		-- How large a pixel that a piece counts is, in the units of the scene.
		local unit_x, unit_y = 1, 1
		local function open()
			--: returns(scenes.Scene)
			local all = read_all()
			local svg, shaped, pictures = prepared.read(all)
			local own = svg or all
			if #own > MOST_BYTES then error("it's larger than 64 MB", 0) end
			local root, why, is_cut = markup.read(own)
			if not root then error(why or "", 0) end
			local new = scenes.read(root, {}, {})
			if is_cut and not new.group.ink and #new.texts == 0 and #new.pictures == 0 then error("the file is incomplete", 0) end
			local pixels = {} --: is(pixels, Map(String, painting.Level))
			if shaped and pictures then
				local by_key, sizes = {}, {} --: is(by_key, Map(String, texts.Shaped)); is(sizes, Map(String, texts.Size))
				for i, key in ipairs(new.texts) do by_key[key] = shaped[i] end
				for i, address in ipairs(new.pictures) do
					local one = pictures[i]
					if one then
						local px = memory.Bytes(4 * one.across * one.down)
						px:write_string(0, one.px)
						sizes[address], pixels[address] = { w = one.w, h = one.h }, { w = one.across, h = one.down, px = px }
					end
				end
				local wanted = #new.texts > 0 or #new.pictures > 0
				if wanted then new = scenes.read(root, by_key, sizes) end
				-- What nobody could make isn't asked for again.
				new.texts, new.pictures = {}, {}
			end
			scene, painter, is_incomplete = new, painting.new(memory, new, pixels), is_cut
			return new
		end

		local function answer(numbers, question)
			--: is(numbers, List(Number)); is(question, String)
			--: returns(List(Number), String)
			if question == "about" then
				local now = scene or open()
				local lacks = #now.lacks > 0 and table.concat(now.lacks, ", "):gsub(", ([^,]*)$", " and %1") .. " aren't shown" or nil
				local problem = is_incomplete and (lacks and lacks .. ", and " or "") .. "the file is incomplete" or lacks or ""
				local said = table.concat({ ("%d"):format(now.width), ("%d"):format(now.height), "1", "1", "0", "svg", problem, "", "8", "0", "" }, "\0") .. "\0"
				local wants = prepared.encode_required_resources(now) or ""
				local room = memory.Bytes(#said + #wants)
				room:write_string(0, said .. wants)
				if not shared_memory.write(0, room) then error("there isn't enough room", 0) end
				return { #said, 0, 0, #wants, FINEST }, ""
			elseif question == "enlarge" then
				local wide, high, now = numbers[1] or 0, numbers[2] or 0, scene
				if not now or not (wide >= 1 and high >= 1) then error("it can't have this size", 0) end
				unit_x, unit_y = now.width / wide, now.height / high
				return {}, ""
			elseif question == "piece" then
				local list = {} --: is(list, List(Number))
				for i, one in ipairs(numbers) do list[i] = one end
				piece = list
				return {}, ""
			elseif question ~= "rows" then error("there is no such question", 0) end
			local now, own, from, count = painter, piece, numbers[1] or 0, numbers[2] or 0
			if not now or not own then error("nothing was asked for", 0) end
			local x, y, w, h, to_w, to_h, how = own[2] or 0, own[3] or 0, own[4] or 0, own[5] or 0, own[6] or 0, own[7] or 0, own[8] or 0
			if not (w >= 1 and h >= 1 and to_w >= 1 and to_h >= 1 and count >= 1 and from >= 0 and from + count <= to_h) then error("there are no such rows", 0) end
			x, y, w, h = x * unit_x, y * unit_y, w * unit_x, h * unit_y
			local is_deep = how >= 4
			local size = is_deep and 8 or 4
			local band = max(1, floor(PIXELS / to_w))
			local room, done = memory.Bytes(4 * to_w * min(band, count)), 0
			while done < count do
				local rows = min(band, count - done)
				now:draw(x, y + (from + done) * h / to_h, to_w / w, to_h / h, to_w, rows, room)
				local part = room:subarray(0, 4 * to_w * rows)
				if is_deep then
					-- 16 bits per color, red first and the low byte first: 257 times as much is the same color.
					local wide = memory.UInt16s(4 * to_w * rows)
					for i = 0, 4 * (to_w * rows - 1), 4 do
						wide:set(i, part:get(i + 2) * DEEP) wide:set(i + 1, part:get(i + 1) * DEEP) wide:set(i + 2, part:get(i) * DEEP) wide:set(i + 3, part:get(i + 3) * DEEP)
					end
					part = wide:bytes()
				end
				if not shared_memory.write(done * to_w * size, part) then error("there isn't enough room", 0) end
				done = done + rows
			end
			return { count * to_w * size }, ""
		end
		return answer
	end
end
