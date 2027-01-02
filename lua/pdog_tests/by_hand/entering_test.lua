-- What real browsers do with a link and with the path of a device, and what another program under the same name gets of
-- them: data/tests/entering.js, with a server of its own on a free port of this machine.
local support = ...

local T = {}

local PAGE = [[<!DOCTYPE html>
<html lang="en"><meta charset="utf-8"><title>Songs</title><p>Come in</p></html>
]]
local LONGEST = 60

-- name: something stands in front under this name, over HTTPS
local function check(kind, name)
	local bun = support.program("BUN", "bun")
	local browser = kind == "firefox" and support.program("FIREFOX", "firefox") or support.program("CHROMIUM", "chromium")
	local log, directory = {}, support.directory()
	local sys = require("linux.system").create_computer({ create_dbus_bus = require("pdog.startup.dbus").create_dbus_bus, create_polled_dbus_connector = require("pdog.startup.dbus").create_polled_dbus_connector,
		create_shared_gpu_image_pool = require("linux.shared_gpu_image_pool").create_shared_gpu_image_pool,
		create_socket_event_loop = require("pdog.startup.socket_event_loop_implementation").create_socket_event_loop, create_image_encoder = require("pdog.startup.image_encoders").create_image_encoder, c = support.libc, harfbuzz_library = support.harfbuzz, memory = support.memory, vector_operation_compiler = support.vector_operation_compiler, architecture = support.architecture, getenv = function() end,
		root = support.root, app_id = "org.example.Test", log = function(message) log[#log + 1] = message end })
	local handing
	local function has(name) return (pcall(directory.read, name)) end
	local ok, why = pcall(function()
		support.run(LONGEST, "sh", "-c", 'timeout -k 5 "$0" "$@" > /dev/null 2> "$5/errors" &', tostring(LONGEST), bun,
			support.root .. "/data/tests/entering.js", kind, browser, directory.path, name or "")
		local stop, is_ended = sys.now_ms() + (LONGEST + 6) * 1000, false
		while name and not has("front") and not has("out") and sys.now_ms() < stop do sys.wait_for_events(20) end
		handing = assert(sys.web_server:host_site({ file_byte_range_codec = require("files.file_codec").Range(require("web.codec").DATA_ONLY_ENDPOINT), file_json_codec = require("files.file_codec").File(require("web.codec").DATA_ONLY_ENDPOINT), site_name = "songs", port = 0, create_shared_objects = function() return {} end, page_build_id = "s1",
			-- Browsers lead every name under "localhost" to this machine.
			get_base_urls = function(port) return { name and directory.read("front") or "http://songs.localhost:" .. port, "http://localhost:" .. port } end,
			get_content = function(path) return path == "/" and { media_type = "text/html; charset=utf-8", body = PAGE } or nil end }))
		directory.write("port", tostring(handing.port))
		directory.write("link", handing:create_invitation_link())
		directory.write("link2", handing:create_invitation_link())
		while not has("out") and sys.now_ms() < stop do
			sys.wait_for_events(20)
			if not is_ended and has("end") then
				local devices = handing.device_registry:list_devices()
				support.eq(#devices, 2, "devices after two links")
				handing:remove_device(devices[2].id)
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
