-- A picture of all screens as a PNG file (docs/capture.md).
--
--   capture(sys) -> function(told): told(bytes, nil, what is to be said about it or nil), or told(nil, why). nil where the screens can't be captured
return function(sys)
	return sys.capturing and function(told)
		sys.capturing().take({ from = "screens", with_pointer = false }, function(taken, why)
			if not taken then return told(nil, why) end
			local image, is_resampled = require("screens.joined")(sys.memory, taken.parts)
			if not image then return told(nil, "there is no screen") end
			told(require("draw.png_file")(sys.memory)(image), nil, is_resampled and "The screens have different scales. Those that aren't the densest were enlarged to fit." or nil)
		end)
	end or nil
end
