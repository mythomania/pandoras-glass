-- Has the PictureEdits (everything.picture_edits) for the pictures of this computer.
--
--   editing_pictures.new({ tools, open, cropping, without, made, put_over }) -> a PictureEdits. open: linux.system's open_picture. cropping: picture.crop_file's. without: picture.metadata.removing's
--     made: of M.made(), whose pictures only this one gives out: each device needs its own, and it stays when the page is loaded again
--     put_over(file, content, told): replaces what the file has. Replaced: before: what it had; is_in_trash: that is in the trash, too
local crop_files = require("picture.crop_file")
local edits = require("everything.picture_edits")
local files = require("files.file")
local pictures = require("picture.picture")
local removing = require("picture.metadata.removing")
local results = require("results")
local sources = require("film.source")

local M = {}

-- What is kept of made pictures and of what files had, for undoing (bytes). The last two always are.
local MOST_BYTES, LEAST_COUNT = 2 ^ 28, 2

--: local Running = results.Running
--: Content = { id = String, bytes = String }
--: Made = { count = Number, all = List(Content) }
--: Replaced = { before = String, is_in_trash = Boolean }
--: PutOver = Function({ files.File, String, results.Told(Replaced) }, { Running })
--: Options = { tools = results.Tools, open = Function({ sources.From, pictures.Opened }, { pictures.Request }), cropping = crop_files.Cropping, without = removing.Without, made = Made, put_over = PutOver }

function M.made() return { count = 0, all = {} } end
--: is_function(M.made, {}, { Made })

function M.new(o)
	--: is(o, Options)
	local made, cropping, tools = o.made, o.cropping, o.tools
	local function keep(bytes)
		--: is(bytes, String)
		made.count = made.count + 1
		local id, all = ("%d"):format(made.count), made.all
		all[#all + 1] = { id = id, bytes = bytes }
		local sum = 0
		for _, one in ipairs(all) do sum = sum + #one.bytes end
		while #all > LEAST_COUNT and sum > MOST_BYTES do sum = sum - #(table.remove(all, 1) or { id = "", bytes = "" }).bytes end
		return id
	end
	--: is_function(keep, { String }, { String })
	local function find(id)
		--: is(id, String)
		for _, one in ipairs(made.all) do if one.id == id then return one.bytes end end
		return nil
	end
	--: is_function(find, { String }, { Optional(String) })
	local GONE = "The edited picture isn't kept anymore."
	local PNG = "\137PNG\r\n\26\n"

	-- Calls run with the open picture and its content, unless it's stopped before. run has to close it.
	local function open(file, steps, fail, run)
		--: is(file, files.File); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(run, Function({ pictures.Picture, String }, {}))
		steps.now(file.read(function(got)
			if got.is ~= "done" then return fail(got) end
			local bytes = got.value
			local request = o.open({ bytes = bytes }, function(picture, why)
				if not picture then return fail(results.failed(why or "Can't read the picture.")) end
				if steps.is_stopped() then
					picture:close()
					return fail({ is = "stopped" })
				end
				run(picture, bytes)
			end)
			steps.now({ stop = function() request:cancel() end })
		end))
	end
	--: is_function(open, { files.File, results.Steps, Function({ results.Trouble }, {}), Function({ pictures.Picture, String }, {}) }, {})

	local function look(file, told)
		--: is(file, files.File); is(told, results.Told(edits.Look))
		local steps = results.steps()
		open(file, steps, function(result) told(result) end, function(picture, bytes)
			local jpeg = cropping.look(bytes)
			local out = { is_png = bytes:sub(1, #PNG) == PNG and picture.count == 1, jpeg = jpeg and { way = picture.way, width = jpeg.width, height = jpeg.height, step_x = jpeg.step_x, step_y = jpeg.step_y } or nil } --: is(out, edits.Look)
			picture:close()
			told(results.done(out))
		end)
		return steps.running
	end
	--: is_function(look, { files.File, results.Told(edits.Look) }, { Running })

	local function make(wanted, told)
		--: is(wanted, edits.Wanted); is(told, results.Told(edits.Made))
		local steps, part = results.steps(), wanted.part
		if wanted.is_bare then
			steps.now(wanted.file.read(function(got)
				if got.is ~= "done" then return told(got) end
				local own_part = part and { x = part.x, y = part.y, width = part.width, height = part.height } --: is(own_part, Optional(pictures.Part))
				o.without(got.value, own_part, function(new, is_png, said)
					if not new then return told(results.failed(said)) end
					local out = { id = keep(new), is_png = is_png, said = said } --: is(out, edits.Made)
					told(results.done(out))
				end)
			end))
			return steps.running
		end
		open(wanted.file, steps, function(result) told(result) end, function(picture, bytes)
			local x, y, w, h = part and part.x or 0, part and part.y or 0, part and part.width or picture.width, part and part.height or picture.height
			-- It comes from another device.
			local is_inside = x >= 0 and y >= 0 and w >= 1 and h >= 1 and x + w <= picture.width and y + h <= picture.height
			if not is_inside or x % 1 + y % 1 + w % 1 + h % 1 > 0 then
				picture:close()
				return told(results.failed("The picture has changed."))
			end
			local jpeg = not wanted.is_png and cropping.look(bytes) or nil
			cropping.crop({ picture = picture, bytes = bytes, jpeg = jpeg, part = { x = x, y = y, width = w, height = h }, is_bare = false }, function(new, why)
				picture:close()
				if not new then return told(results.failed("Can't read the picture" .. (why and ": " .. why or "."))) end
				local out = { id = keep(new.bytes), is_png = new.is_png, said = new.lost } --: is(out, edits.Made)
				told(results.done(out))
			end)
		end)
		return steps.running
	end
	--: is_function(make, { edits.Wanted, results.Told(edits.Made) }, { Running })

	local own = { look = look, make = make, read = function(id, told)
		local bytes = find(id)
		return results.later(tools, told, bytes and results.done(bytes) or results.failed(GONE))
	end, add = function(what, told)
		local bytes, add_file = find(what.id), what.folder.add_file
		if not bytes then return results.later(tools, told, results.failed(GONE)) end
		if not add_file then return results.later(tools, told, results.failed("Files can't be added there.")) end
		return add_file({ name = what.name, content = bytes }, function(result)
			if result.is == "done" then told(results.nothing) else told(result) end
		end)
	end, replace = function(what, told)
		local bytes = find(what.id)
		if not bytes then return results.later(tools, told, results.failed(GONE)) end
		return o.put_over(what.file, bytes, function(result)
			if result.is ~= "done" then return told(result) end
			local before = { id = keep(result.value.before), is_in_trash = result.value.is_in_trash } --: is(before, edits.Before)
			told(results.done(before))
		end)
	end } --: is(own, edits.PictureEdits)
	return own
end
--: is_function(M.new, { Options }, { edits.PictureEdits })

return M
