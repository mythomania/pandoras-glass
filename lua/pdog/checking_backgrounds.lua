-- Tells which background pictures of the settings can't be read, each once until it can be, or until the settings no longer name it.
--
--   checking_backgrounds.new({ read, home, told }) -> { check, check_all }. read: linux.system's read_picture. told(text, why): why is for the log
--     check(file): this one, even if it could be read before. check_all(layers): those of these layers of the settings that couldn't be read or weren't looked at yet
local declared_settings = require("pdog.settings_schema")
local pictures = require("image.image_reader")
local sources = require("video.media_source")

local M = {}

-- Reading it this small is enough to know that it can be decoded.
local SIDE = 16

--: Options = { read = Function({ sources.MediaSource, pictures.ImageReadOptions, pictures.ImageReadCallback }, { pictures.Request }), home = String, told = Function({ String, String }, {}) }
--: is_data_type(Options)
--: Checking = { check = Function({ String }, {}), check_all = Function({ List(declared_settings.Layer) }, {}) }

function M.new(o)
	--: is(o, Options)
	--: returns(Checking)
	-- By path as in the settings: "reading", "read" or "told".
	local known = {} --: is(known, Map(String, String))
	local function check(file)
		--: is(file, String)
		--: returns()
		local before = known[file]
		if before == "reading" then return end
		known[file] = "reading"
		o.read({ path = file:sub(1, 2) == "~/" and o.home .. file:sub(2) or file }, { max_output_size = { width = SIDE, height = SIDE } }, function(image, why)
			known[file] = image and "read" or "told"
			if not image and before ~= "told" then o.told("Can't read the background image “" .. file .. "”.", why or "") end
		end)
	end
	return { check = check, check_all = function(layers)
		local named = {} --: is(named, Set(String))
		for _, one in ipairs(layers) do
			local file = one.background_picture.path.explicit_value
			if file and file ~= "" then named[file] = true end
		end
		for file, now in pairs(known) do if not named[file] and now ~= "reading" then known[file] = nil end end
		for file in pairs(named) do if known[file] ~= "read" then check(file) end end
	end }
end

return M
