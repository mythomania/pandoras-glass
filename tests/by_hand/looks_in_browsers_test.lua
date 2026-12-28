-- What draw.list draws, next to what Chromium, with and without a GPU (which it computes itself), and Firefox make of the same in CSS: tests/looks/cases.lua.
local support = ...

local LUAJIT, COMPARE = support.root .. "/bin/luajit", support.root .. "/tests/looks/compare.lua"
local WITHOUT_GPU = { "--disable-gpu" }
local WITH_GPU = { "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--enable-gpu-rasterization", "--ignore-gpu-blocklist" }

local T = {}

-- Raises an error if a case is further from the browsers than they are from each other. A fixed tolerance would be wrong: along a round corner, Chromium's own two
-- ways differ by up to 58 of 255. scale: how many pixels one of CSS has. At 1.5, texts and what is cut differ, as docs/screens.md says ("The tolerance").
local function compare(scale)
	--: is(scale, Number)
	local chromium, firefox = support.program("CHROMIUM", "chromium"), support.program("FIREFOX", "firefox")
	local directory = support.directory()
	local at = directory.path
	local function run(...)
		local ok, printed = support.run(100, ...)
		return ok and printed or error(printed, 0)
	end
	local ok, found = pcall(function()
		local w, h = run(LUAJIT, COMPARE, "page", at, tostring(scale)):match("(%d+)%s+(%d+)")
		local function by_chromium(name, more)
			local words = { chromium, "--headless", "--hide-scrollbars", "--force-color-profile=srgb", "--force-device-scale-factor=" .. scale, "--allow-file-access-from-files",
				"--user-data-dir=" .. at .. "/profile_" .. name, "--window-size=" .. w .. "," .. h, "--screenshot=" .. at .. "/" .. name .. ".png" }
			for _, word in ipairs(more) do words[#words + 1] = word end
			words[#words + 1] = "file://" .. at .. "/index.html"
			run(unpack(words))
		end
		by_chromium("chromium", WITHOUT_GPU)
		by_chromium("chromium_gpu", WITH_GPU)
		assert(support.files.replace_file(at .. "/profile_firefox/user.js", 'user_pref("gfx.color_management.mode", 0)\n'))
		run(firefox, "--headless", "--no-remote", "--profile", at .. "/profile_firefox", "--window-size=" .. w * scale .. "," .. h * scale, "--screenshot", at .. "/firefox.png", "file://" .. at .. "/zoomed.html")
		run(LUAJIT, COMPARE, "ours", at, tostring(scale))
		return run(LUAJIT, COMPARE, "diff", at, "ours", "chromium", "chromium_gpu", "firefox")
	end)
	directory.remove()
	if not ok then error(found, 0) end
	assert(not found:find("FURTHER", 1, true), found)
end
--: is_function(compare, { Number }, {})

function T.as_near_to_the_browsers_as_they_are_to_each_other() compare(1) end
function T.as_near_with_two_pixels_for_one() compare(2) end

return T
