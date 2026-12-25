-- What real browsers do with a link and with the path of a device, and what another program under the same name gets of
-- them: tests/entering.js, with a server of its own on a free port of this machine.
local support = ...

local T = {}

local PAGE = [[<!DOCTYPE html>
<html lang="en"><meta charset="utf-8"><title>Songs</title><p>Come in</p></html>
]]
-- What it takes is much less (seconds).
local LONGEST = 60

-- name: something stands in front under this name, over HTTPS
local function check(kind, name)
	local bun = support.program("BUN", "bun")
	if not bun then support.skip("there is no bun, which drives the browsers (BUN says where it is)") end
	local browser = kind == "firefox" and support.program("FIREFOX", "firefox", "firefox-esr")
		or kind == "chromium" and support.program("CHROMIUM", "chromium", "chromium-browser", "google-chrome")
	if not browser then support.skip(("there is no %s in PATH (%s says where it is)"):format(kind, kind:upper())) end
	local log, directory = {}, support.directory()
	local sys = require("linux.system")({ c = support.libc, hb = support.harfbuzz, memory = support.memory, architecture = support.architecture, getenv = function() end,
		root = support.root, app_id = "org.example.Test", shm_name = "test", log = function(message) log[#log + 1] = message end })
	local handing
	local function has(name) return (pcall(directory.read, name)) end
	local ok, why = pcall(function()
		support.run(LONGEST, "sh", "-c", 'timeout -k 5 "$0" "$@" > /dev/null 2> "$5/errors" &', tostring(LONGEST), bun,
			support.root .. "/tests/entering.js", kind, browser, directory.path, name or "")
		local stop, is_ended = sys.now_ms() + (LONGEST + 6) * 1000, false
		while name and not has("front") and not has("out") and sys.now_ms() < stop do sys.wait(20) end
		handing = assert(sys.web:hand_out({ name = "songs", port = 0, things = function() return {} end, stamp = "s1",
			-- Browsers lead every name under "localhost" to this machine.
			origins = function(port) return { name and directory.read("front") or "http://songs.localhost:" .. port, "http://localhost:" .. port } end,
			content = function(path) return path == "/" and { type = "text/html; charset=utf-8", body = PAGE } or nil end }))
		directory.write("port", tostring(handing.port))
		directory.write("link", handing:invite())
		directory.write("link2", handing:invite())
		while not has("out") and sys.now_ms() < stop do
			sys.wait(20)
			if not is_ended and has("end") then
				local devices = handing.devices:list()
				support.eq(#devices, 1, "devices after two links")
				handing:finish(devices[1].id)
				directory.write("ended", "")
				is_ended = true
			end
		end
		if not has("out") then error(kind .. " didn't get through: " .. directory.read("errors"), 0) end
		local wrong = directory.read("out")
		if wrong ~= "" then error(wrong, 0) end
		support.eq(#log, 0, log[1])
	end)
	if handing then handing:stop() end
	directory.remove()
	if not ok then error(why, 0) end
end

function T.a_device_comes_in_and_others_get_nothing_of_it_in_chromium() check("chromium") end
function T.a_device_comes_in_and_others_get_nothing_of_it_in_firefox() check("firefox") end
function T.the_same_over_https_through_a_program_in_front_in_chromium() check("chromium", "songs.example.test") end
function T.the_same_over_https_through_a_program_in_front_in_firefox() check("firefox", "songs.example.test") end

return T
