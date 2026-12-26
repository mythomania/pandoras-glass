-- Makes the small pictures of picture.small.
--
--   making_small.new({ read_picture (linux.system's), memory }) -> a Smalls
local jpeg_file = require("picture.jpeg_file")
local memories = require("bind.memory")
local picture = require("picture.picture")
local png_file = require("draw.png_file")
local results = require("results")
local small = require("picture.small")
local source = require("film.source")

local M = {}

--: local Smalls = small.Smalls
--: Tools = { read_picture = Function({ source.From, picture.Wanted, picture.Shown }, { picture.Request }), memory = memories.Memory }

function M.new(o)
	--: is(o, Tools)
	local write_jpeg, write_png = jpeg_file(o.memory), png_file(o.memory)
	local function read(wanted, told)
		--: is(wanted, small.Wanted)
		--: is(told, results.Told(results.Content(String)))
		local steps = results.steps()
		steps.now(wanted.file.read(function(got)
			if got.is ~= "done" then return told(got) end
			local is_over = false
			local request = o.read_picture({ bytes = got.value }, { fit = { width = wanted.width, height = wanted.height } }, function(image, why)
				if is_over then return end
				is_over = true
				if not image then return told(results.failed(why or "It can't be read.")) end
				local is_opaque = true
				for i = 0, image.w * image.h - 1 do is_opaque = is_opaque and image.px:get(i) % 2 ^ 32 >= 0xFF000000 end
				told(results.done((is_opaque and write_jpeg or write_png)(image)))
			end)
			steps.now({ stop = function()
				if is_over then return end
				is_over = true
				request:cancel()
				told({ is = "stopped" })
			end })
		end))
		return steps.running
	end
	return { read = read }
end
--: is_function(M.new, { Tools }, { Smalls })

return M
