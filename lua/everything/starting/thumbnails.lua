-- Where the thumbnails of images and videos are kept between two starts, for everything.smalls.
--
--   thumbnails({ sys, settings, log, path_of, ways }) -> a smalls.Kept, or nil if there is no place for them
--     path_of(at): the path of a file on this computer, or nil: nothing is kept of others. ways: the one with the id "picture" reads what was kept
local looks = require("picture.looks")
local memories = require("bind.memory")
local raster = require("draw.raster")
local results = require("results")
local settings = require("everything.settings")
local smalls = require("everything.smalls")
local staying = require("files.staying")
local way = require("everything.way")

--: Options = {
--:   sys = {
--:     memory = memories.Memory,
--:     small_looks = Function({ { staying = Optional(staying.Staying), most_bytes = Function({}, { Number }) } }, { Optional(looks.Looks), Optional(String) }),
--:   },
--:   settings = settings.Settings,
--:   log = Function({ String }, {}),
--:   path_of = Function({ String }, { Optional(String) }),
--:   ways = List(way.Way),
--: }

-- What picture.looks keeps are PNG files.
local PNG = "\137PNG\r\n\26\n"

return function(o)
	--: is(o, Options)
	local function most_bytes() return o.settings.now().max_thumbnails_megabytes.value * 1000000 end
	local found, why = o.sys.small_looks({ staying = nil, most_bytes = most_bytes })
	if not found then
		o.log("Thumbnails can't be kept: " .. (why or "unknown error"))
		return nil
	end
	local kept, of_picture = found, nil --: is(of_picture, Optional(way.Way))
	for _, one in ipairs(o.ways) do if one.id == "picture" then of_picture = one end end
	local function image_of(small)
		--: is(small, way.Small)
		local picture = small.picture
		if not picture then return nil end
		local px, count = picture.px, picture.w * picture.h
		local own = o.sys.memory.UInt32s(count)
		for i = 0, count - 1 do own:set(i, px:get(i)) end
		return { px = own, w = picture.w, h = picture.h }
	end
	--: is_function(image_of, { way.Small }, { Optional(raster.Image) })
	local function around(at, small)
		--: is(at, String); is(small, Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {}))
		local path = most_bytes() > 0 and o.path_of(at) or nil
		if not path then return small end
		return function(begins, read, side, told, of)
			local last = nil --: is(last, Optional(way.Small))
			looks.around(kept, path, function(first, read_it, wanted, hear)
				-- What was kept is a picture, whatever the file is.
				local make = first:sub(1, #PNG) == PNG and of_picture and of_picture.small or small
				make(first, read_it, wanted, function(new)
					last = new
					hear(new and { picture = image_of(new), text = new.text, known = nil })
				end, of)
			end)(begins, read, side, function(look) told(look and last) end)
		end
	end
	--: is_function(around, { String, Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {}) }, { Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {}) })
	return { around = around, forget = function(paths)
		--: is(paths, List(String))
		for _, path in ipairs(paths) do kept.forget(path) end
	end }
end
