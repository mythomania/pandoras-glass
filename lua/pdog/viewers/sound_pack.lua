-- Viewer for Mechvibes sound packs (docs/key_sounds.md): a page with a keyboard that plays the sounds when keys are pressed or clicked. A sound pack is a folder that contains its config.json, or a ZIP with
-- that file at the top level or in the only top-level folder. Sound packs have no file extension, so every folder and every ZIP that is opened is checked for a config.json.
--
--   sound_pack.new(disk_addresses, dependencies) -> { pack_folder_viewer, pack_file_viewer, alternative_folder_view }
--     dependencies: SoundPackDependencies:
--       sound_output: audio_io.sound_output.SoundOutput. pack_sound_decoder: decoded_sounds.SoundDecoder
--       decode_pack_icon(bytes, max_size_px, callback): calls back with the image, or nil if it can't be decoded
--       generate_random_bytes(count). default_folder_viewer: the Way of pdog.viewers.folder
--     pack_folder_viewer, pack_file_viewer: Ways for folders and for ZIP files
--     alternative_folder_view: pdog.viewers.alternative_views Other that shows the pack as an ordinary folder
--
-- Paths from the pack are only resolved among the entries of its folder, so they can't lead outside it (pdog.resource_client). Links aren't followed.
local also = require("pdog.viewers.alternative_views")
local changes = require("object_store.change_tracking")
local decoded_sounds = require("key_sounds.decoded_sounds")
local key_places = require("key_sounds.key_places")
local looks = require("ui.style_sheets")
local mechvibes_pack = require("key_sounds.mechvibes_pack")
local pixel_images = require("draw.pixel_image")
local planes = require("ui.zoomable_plane")
local results = require("results")
local seens = require("pdog.theme")
local sound_outputs = require("audio_io.sound_output")
local thing = require("pdog.resource")
local things = require("ui.page_description")
local typed_sounds = require("key_sounds.typed_sounds")
local values = require("web.json_validation")
local way = require("pdog.viewer")
local zip_beginning = require("key_sounds.zip_beginning")
local json = require("web.json")
--: local disk = require("pdog.disk")

local M = {}

--: local PhysicalKey = key_places.PhysicalKey
--: local json_codec_types = require("web.json_codec_types")
--: SoundPackDependencies = {
--:   sound_output = sound_outputs.SoundOutput,
--:   pack_sound_decoder = decoded_sounds.SoundDecoder,
--:   decode_pack_icon = Function({ String, Number, Function({ Optional(pixel_images.PixelImage) }, {}) }, {}),
--:   generate_random_bytes = Function({ Number }, { String }),
--:   default_folder_viewer = way.Viewer,
--:   file_byte_range_codec = json_codec_types.FileByteRangeCodec,
--: }
--: is_data_type(SoundPackDependencies)
--: extends(SoundPackDependencies, json_codec_types.FileByteRangeCodecNeed)
--: SoundPackViewers = {
--:   pack_folder_viewer = way.Viewer,
--:   pack_file_viewer = way.Viewer,
--:   alternative_folder_view = also.AlternativeView,
--: }
--: PackStyles = {
--:   styled_document = seens.Document,
--:   pack_sheet = looks.StyleSheet,
--: }
-- key_bounds: in units of the plane.
--: DrawnKey = {
--:   physical_key = PhysicalKey,
--:   key_bounds = planes.PlaneArea,
--: }

local FOLDER_TYPE, FILE_TYPE, CONFIG_NAME = "folders.folder.Folder", "files.file.File", "config.json"
-- In units of the plane. KEY_UNIT: width of a letter key including KEY_GAP. EXTRA_KEYS_MARGIN: between the keyboard and the additional keys below it.
local KEY_UNIT, KEY_GAP, EXTRA_KEYS_MARGIN, VERTICAL_MARGIN = 40, 4, 16, 8
local MAX_ICON_SIZE_PX, MAX_ICON_BYTES = 128, 8 * 2 ^ 20
local ZIP_SIGNATURE = "PK\3\4"

-- path_names: the path relative to the folder. The result is the content of the file.
local function read_file_in_folder(file_byte_range_codec, context, folder_address, path_names, max_bytes, callback)
	--: is(file_byte_range_codec, json_codec_types.FileByteRangeCodec)
	--: is(context, way.ViewerContext); is(folder_address, String); is(path_names, List(String)); is(max_bytes, Number); is(callback, results.ResultCallback(String))
	--: returns()
	local address = folder_address
	for _, name in ipairs(path_names) do address = thing.in_folder(context.resource_client, address, name) end
	context.resource_client.find_resource(address, function(result)
		if result.discriminator ~= "done" then return callback(results.failed("file not found")) end
		local item = thing.read(context.types, result.value.type_name, result.value.value)
		local file = item and thing.find_part_of_type(context.types, item, FILE_TYPE)
		if not file then return callback(results.failed("not a file")) end
		local size_bytes = file.value.size_bytes
		local too_large_result = results.failed("larger than " .. max_bytes / 2 ^ 20 .. " MiB")
		if type(size_bytes) == "number" and size_bytes > max_bytes then return callback(too_large_result) end
		context.resource_client.call(file.versioned_address, "read_part", json.parse_surrogateescape(file_byte_range_codec.write({ from_byte = 0, byte_count = max_bytes + 1 }, "")), function(read_result)
			local bytes = read_result.discriminator == "done" and read_result.value.value or nil
			if type(bytes) ~= "string" then return callback(results.failed("can't be read")) end
			if #bytes > max_bytes then return callback(too_large_result) end
			callback(results.success(bytes))
		end)
	end)
end

-- Calls back with the address of the only top-level folder of a ZIP if that folder contains the config.json of a sound pack, otherwise with nil. __MACOSX is ignored, like in Mechvibes (is_archive_noise in soundpack_validator.rs).
-- Listing an archive with many entries is slow, so config.json is checked first.
local function find_pack_folder(file_byte_range_codec, context, archive_address, first_bytes, callback)
	--: is(file_byte_range_codec, json_codec_types.FileByteRangeCodec)
	--: is(context, way.ViewerContext); is(archive_address, String); is(first_bytes, String); is(callback, Function({ Optional(String) }, {}))
	--: returns()
	local folder_name = zip_beginning.find_first_folder(first_bytes)
	if not folder_name then return callback(nil) end
	read_file_in_folder(file_byte_range_codec, context, archive_address, { folder_name, CONFIG_NAME }, mechvibes_pack.MAX_CONFIG_BYTES, function(result)
		if result.discriminator ~= "done" or not mechvibes_pack.may_be_pack(result.value) then return callback(nil) end
		context.resource_client.call(archive_address, "list", nil, function(list_result)
			local listing_fields = list_result.discriminator == "done" and values.expect_fields(list_result.value.value) or nil
			if not listing_fields or listing_fields.more then return callback(nil) end
			for _, json_value in ipairs(values.expect_items(listing_fields.items)) do
				local entry_fields = values.expect_fields(json_value)
				if entry_fields.discriminator == "folder" and entry_fields.name ~= folder_name and entry_fields.name ~= "__MACOSX" then return callback(nil) end
			end
			callback(thing.in_folder(context.resource_client, archive_address, folder_name))
		end)
	end)
end

local function with_opacity(color, opacity)
	--: is(color, Number); is(opacity, Number)
	--: returns(Number)
	local alpha = math.floor(color / 0x1000000)
	return color - alpha * 0x1000000 + math.floor(alpha * opacity + 0.5) * 0x1000000
end

local function layout_keys(pack)
	--: is(pack, mechvibes_pack.KeySoundPack)
	--: returns(List(DrawnKey), Number)
	local drawn_keys, x, y, has_extra_keys = {}, 0, VERTICAL_MARGIN + key_places.KEYBOARD_HEIGHT * KEY_UNIT + EXTRA_KEYS_MARGIN, false --: is(drawn_keys, List(DrawnKey))
	for _, key in ipairs(key_places.ALL_KEYS) do
		local key_x, key_y = key.key_x, key.key_y
		local width, height = key.key_width * KEY_UNIT, key.key_height * KEY_UNIT
		if key_x and key_y then drawn_keys[#drawn_keys + 1] = { physical_key = key, key_bounds = { x = key_x * KEY_UNIT, y = VERTICAL_MARGIN + key_y * KEY_UNIT, width = width - KEY_GAP, height = height - KEY_GAP } }
		-- Most keyboards don't have these keys, so they are only drawn if the pack has a sound for them.
		elseif pack.key_sounds_by_code[key.w3c_code] then
			if x + width > key_places.KEYBOARD_WIDTH * KEY_UNIT then x, y = 0, y + KEY_UNIT end
			drawn_keys[#drawn_keys + 1] = { physical_key = key, key_bounds = { x = x, y = y, width = width - KEY_GAP, height = height - KEY_GAP } }
			x, has_extra_keys = x + width, true
		end
	end
	return drawn_keys, (has_extra_keys and y + KEY_UNIT or VERTICAL_MARGIN + key_places.KEYBOARD_HEIGHT * KEY_UNIT) + VERTICAL_MARGIN
end

function M.new(disk_addresses, dependencies)
	--: is(disk_addresses, disk.DiskAddresses); is(dependencies, SoundPackDependencies)
	--: returns(SoundPackViewers)
	local sound_output, open_view_count = dependencies.sound_output, 0
	local function random_integer(count)
		--: is(count, Number)
		--: returns(Number)
		local bytes = dependencies.generate_random_bytes(4)
		return ((bytes:byte(1) or 0) * 65536 + (bytes:byte(2) or 0) * 256 + (bytes:byte(3) or 0)) % count + 1
	end

	-- show_files_action: the id of the action that shows the files. Calls back with nil if the folder isn't a sound pack.
	local function show(context, folder_address, show_files_action, callback)
		--: is(context, way.ViewerContext); is(folder_address, String); is(show_files_action, String); is(callback, Function({ Optional(way.View) }, {}))
		--: returns()
		local change_log, is_closed, load_count = changes.create_change_log(), false, 0
		local plane = context.kept:get_plane_view("keyboard")
		local pack, open_error_message, icon = nil, nil, nil --: is(pack, Optional(mechvibes_pack.KeySoundPack)); is(open_error_message, Optional(String)); is(icon, Optional(pixel_images.PixelImage))
		local decoded_pack, player = nil, nil --: is(decoded_pack, Optional(decoded_sounds.DecodedSounds)); is(player, Optional(typed_sounds.KeySoundPlayer))
		local drawn_keys, plane_height = {}, 0 --: is(drawn_keys, List(DrawnKey))
		-- As part of another thing's window: key_moved is then called on the view of that thing instead.
		local instructions = context.starts_still and "Click a key to play its sound." or "Press or click a key to play its sound."
		local clicked_key, cached_styles = nil, nil --: is(clicked_key, Optional(String)); is(cached_styles, Optional(PackStyles))
		local function notify_change()
			--: returns()
			if not is_closed then change_log:record_change("") end
		end
		local function stop_sounds()
			--: returns()
			local current_decoded_pack, current_player = decoded_pack, player
			if current_decoded_pack then current_decoded_pack.stop_decoding() end
			if current_player then current_player.stop_all_sounds() end
			decoded_pack, player, clicked_key = nil, nil, nil
		end
		-- on_loaded(is_pack)
		local function load(on_loaded)
			--: is(on_loaded, Function({ Boolean }, {}))
			--: returns()
			load_count = load_count + 1
			local this_load = load_count
			read_file_in_folder(dependencies.file_byte_range_codec, context, folder_address, { CONFIG_NAME }, mechvibes_pack.MAX_CONFIG_BYTES, function(result)
				if is_closed or this_load ~= load_count then return end
				if result.discriminator ~= "done" then return on_loaded(false) end
				local new_pack, error_message = mechvibes_pack.read(result.value)
				if not new_pack and not error_message then return on_loaded(false) end
				stop_sounds()
				pack, open_error_message, icon = new_pack, error_message, nil
				if new_pack then
					drawn_keys, plane_height = layout_keys(new_pack)
					local tools = { sound_decoder = dependencies.pack_sound_decoder, read_pack_file = function(path_names, read_callback) read_file_in_folder(dependencies.file_byte_range_codec, context, folder_address, path_names, decoded_sounds.MAX_FILE_BYTES, read_callback) end, start_timer = function(ms, on_timeout)
						local timer = context.timers:schedule_after(ms, on_timeout)
						return function() context.timers:cancel_timer(timer) end
					end } --: is(tools, decoded_sounds.DecodingTools)
					local new_decoded_pack = decoded_sounds.decode(tools, new_pack, notify_change)
					decoded_pack, player = new_decoded_pack, typed_sounds.new(sound_output, new_pack, new_decoded_pack, random_integer)
					local icon_path_names = new_pack.icon_path and mechvibes_pack.split_relative_path(new_pack.icon_path)
					if icon_path_names then
						read_file_in_folder(dependencies.file_byte_range_codec, context, folder_address, icon_path_names, MAX_ICON_BYTES, function(icon_result)
							if icon_result.discriminator ~= "done" or is_closed or this_load ~= load_count then return end
							dependencies.decode_pack_icon(icon_result.value, MAX_ICON_SIZE_PX, function(decoded_icon)
								if is_closed or this_load ~= load_count then return end
								icon = decoded_icon
								notify_change()
							end)
						end)
					end
				end
				notify_change()
				on_loaded(true)
			end)
		end

		local function find_playable_sounds(w3c_code)
			--: is(w3c_code, String)
			--: returns(Boolean, Boolean)
			local key_sound, current_decoded_pack = pack and pack.key_sounds_by_code[w3c_code], decoded_pack
			if not key_sound or not current_decoded_pack then return false, false end
			local has_press_sound, has_release_sound = false, false
			for _, variant in ipairs(key_sound.sound_variants) do
				local press_segment, release_segment = variant.press_segment, variant.release_segment
				-- Until decoding has finished, every sound that the pack defines counts as playable.
				has_press_sound = has_press_sound or press_segment ~= nil and (not current_decoded_pack.has_decoded_all() or current_decoded_pack.find_sound(key_sound.audio_path, press_segment) ~= nil)
				has_release_sound = has_release_sound or release_segment ~= nil and (not current_decoded_pack.has_decoded_all() or current_decoded_pack.find_sound(key_sound.audio_path, release_segment) ~= nil)
			end
			return has_press_sound, has_release_sound
		end
		local function press_key(w3c_code)
			--: is(w3c_code, String)
			--: returns()
			local current_player = player
			if current_player then current_player.press_key(w3c_code) end
			notify_change()
		end
		local function release_key(w3c_code)
			--: is(w3c_code, String)
			--: returns()
			local current_player = player
			if current_player then current_player.release_key(w3c_code) end
			notify_change()
		end
		local function key_at(x, y)
			--: is(x, Number); is(y, Number)
			--: returns(Optional(String))
			for _, drawn_key in ipairs(drawn_keys) do
				local bounds = drawn_key.key_bounds
				if x >= bounds.x and y >= bounds.y and x < bounds.x + bounds.width and y < bounds.y + bounds.height then return drawn_key.physical_key.w3c_code end
			end
			return nil
		end
		local function release_clicked_key()
			--: returns()
			local w3c_code = clicked_key
			clicked_key = nil
			if w3c_code then release_key(w3c_code) end
		end
		local pointer_handler = { on_pointer_down = function(pointer_position)
			local w3c_code, current_player = key_at(pointer_position.x, pointer_position.y), player
			release_clicked_key()
			-- Ignore clicks on a key that is held down on the keyboard.
			if not w3c_code or not current_player or current_player.is_key_down(w3c_code) then return end
			clicked_key = w3c_code
			press_key(w3c_code)
		end, on_pointer_move = function() end, on_pointer_up = release_clicked_key, cancel_stroke = function()
			local was_pressed = clicked_key ~= nil
			release_clicked_key()
			return was_pressed
		end, get_cursor_shape = function() return nil end } --: is(pointer_handler, planes.PlaneTool)

		local function current_styles()
			--: returns(looks.StyleSheet, seens.Document)
			local document, styles = context.get_theme("sound_pack", context.resource).document, cached_styles
			if styles and styles.styled_document == document then return styles.pack_sheet, document end
			local text_color, secondary_text_color = looks.create_color("pack-ink", document.ink), looks.create_color("pack-pale", document.pale)
			local style_sheet = looks.create_style_sheet({
				pack_key = { element_kind = "mark", font_size_rem = 0.75, text_color = text_color, text_align = "center", padding_top_rem = 0.8 },
				pack_key_silent = { element_kind = "mark", font_size_rem = 0.75, text_color = secondary_text_color, text_align = "center", padding_top_rem = 0.8, opacity = 0.6 },
				pack_top = { element_kind = "group", layout = { discriminator = "down", gap_rem = 0.375 }, padding_top_rem = 0.75 },
				pack_head = { element_kind = "group", layout = { discriminator = "across", gap_rem = 0.75 } },
				pack_said = { element_kind = "group", layout = { discriminator = "down", gap_rem = 0.125 } },
				pack_icon = { element_kind = "picture", max_width_rem = 4, max_height_rem = 4 },
				pack_note = { element_kind = "text", font_size_rem = 0.875, text_color = secondary_text_color },
				-- Contains everything of variable length and has a maximum height, so that the keyboard always stays visible.
				pack_details = { element_kind = "group", layout = { discriminator = "down", gap_rem = 0.125 }, max_height_rem = 4.5 },
				pack_keyboard = { element_kind = "plane" },
			})
			cached_styles = { styled_document = document, pack_sheet = style_sheet }
			return style_sheet, document
		end
		local key_background_layer = { version = 0, draw = function(display_list, plane_width)
			local _, document = current_styles()
			local scale, current_player = plane_width / (key_places.KEYBOARD_WIDTH * KEY_UNIT), player
			for _, drawn_key in ipairs(drawn_keys) do
				local w3c_code, bounds = drawn_key.physical_key.w3c_code, drawn_key.key_bounds
				local has_press_sound, has_release_sound = find_playable_sounds(w3c_code)
				local is_down = current_player ~= nil and current_player.is_key_down(w3c_code)
				local fill_color = is_down and with_opacity(document.accent, 0.5) or (has_press_sound or has_release_sound) and document.raised or nil
				local border_color = is_down and document.accent or with_opacity(document.line, (has_press_sound or has_release_sound) and 1 or 0.4)
				display_list:round_rect(bounds.x * scale, bounds.y * scale, bounds.width * scale, bounds.height * scale, 5 * scale, fill_color, math.max(1, scale), border_color)
			end
		end } --: is(key_background_layer, planes.PlaneOverlay)

		local function build_page()
			--: returns(things.Page)
			change_log:record_read("")
			local style_sheet, document = current_styles()
			if plane.tool ~= pointer_handler then
				plane:set_tool(pointer_handler)
				plane:set_fit_mode("whole")
				plane:request_focus()
			end
			local current_pack, current_decoded_pack, current_player = pack, decoded_pack, player
			local title = current_pack and current_pack.pack_title or context.resource.name
			local heading_elements = { { discriminator = "heading", key = "name", text = title } } --: is(heading_elements, List(things.PageElement))
			local function add_note(key, text)
				--: is(key, String); is(text, String)
				--: returns()
				heading_elements[#heading_elements + 1] = { discriminator = "text", key = key, style_rule = style_sheet.pack_note, text = text }
			end
			if current_pack then
				if current_pack.pack_author then add_note("author", "By " .. current_pack.pack_author) end
				add_note("format", "Mechvibes sound pack, format " .. current_pack.format_version .. (current_pack.pack_version and ". Version " .. current_pack.pack_version or ""))
			end
			local header_elements = {} --: is(header_elements, List(things.PageElement))
			if icon then header_elements[1] = { discriminator = "picture", key = "icon", style_rule = style_sheet.pack_icon, picture_name = "icon", alternative_text = "" } end
			header_elements[#header_elements + 1] = { discriminator = "group", key = "said", style_rule = style_sheet.pack_said, children = heading_elements }
			local page_elements = { { discriminator = "group", key = "head", style_rule = style_sheet.pack_head, children = header_elements } } --: is(page_elements, List(things.PageElement))
			local description, detail_elements = current_pack and current_pack.pack_description, {} --: is(detail_elements, List(things.PageElement))
			if current_pack and current_decoded_pack then
				page_elements[#page_elements + 1] = { discriminator = "text", key = "state", live_region_politeness = "status", style_rule = style_sheet.pack_note, text = current_decoded_pack.has_decoded_all() and instructions or "Loading sounds…" }
			end
			local function add_error(error_message)
				--: is(error_message, String)
				--: returns()
				detail_elements[#detail_elements + 1] = { discriminator = "text", key = "fault " .. #detail_elements, text = error_message }
			end
			local output_error_message = current_player and current_player.output_error_message()
			if open_error_message then add_error("Can't open sound pack: " .. (open_error_message:gsub("%.$", "")) .. ".") end
			if output_error_message then add_error("No sound output: " .. (output_error_message:gsub("%.$", "")) .. ".") end
			for _, error_message in ipairs(current_pack and current_pack.pack_error_messages or {}) do add_error(error_message) end
			for _, error_message in ipairs(current_decoded_pack and current_decoded_pack.decoding_error_messages() or {}) do add_error(error_message) end
			if current_pack and current_pack.has_random_pitch then add_error("Random pitch isn't supported.") end
			if description then detail_elements[#detail_elements + 1] = { discriminator = "text", key = "about", text = description } end
			if #detail_elements > 0 then page_elements[#page_elements + 1] = { discriminator = "group", key = "details", accessible_name = "Details", style_rule = style_sheet.pack_details, children = detail_elements } end
			page_elements[#page_elements + 1] = { discriminator = "group", key = "buttons", style_rule = document.sheet.both, children = { { discriminator = "button", key = "files", style_rule = document.sheet.choice, text = "Show files", press = function() context.run(show_files_action, { context.resource }) end } } }
			local elements_above_keyboard = { { discriminator = "group", key = "", style_rule = style_sheet.pack_top, children = page_elements } } --: is(elements_above_keyboard, List(things.PageElement))
			if not current_pack then return { title = title, style_sheet = document.sheet, header_elements = elements_above_keyboard, main_element = { discriminator = "text", key = "none", text = "" } } end
			local key_marks = {} --: is(key_marks, List(planes.PlaneMark))
			for i, drawn_key in ipairs(drawn_keys) do
				local has_press_sound, has_release_sound = find_playable_sounds(drawn_key.physical_key.w3c_code)
				local bounds = drawn_key.key_bounds
				key_marks[i] = { key = drawn_key.physical_key.w3c_code, style_rule = (has_press_sound or has_release_sound) and style_sheet.pack_key or style_sheet.pack_key_silent, x = bounds.x, y = bounds.y, width = bounds.width, height = bounds.height, text = drawn_key.physical_key.key_legend }
			end
			key_background_layer.version = key_background_layer.version + 1
			return { title = title, style_sheet = document.sheet, header_elements = elements_above_keyboard, main_element = { discriminator = "plane", key = "keyboard", style_rule = style_sheet.pack_keyboard, accessible_name = "Keyboard. " .. instructions, content_width = key_places.KEYBOARD_WIDTH * KEY_UNIT, content_height = plane_height, plane_view = plane, overlay = key_background_layer, marks = key_marks } }
		end

		load(function(is_pack)
			if not is_pack then
				is_closed = true
				return callback(nil)
			end
			open_view_count = open_view_count + 1
			sound_output:set_kept_ready(true)
			local view = { page = build_page, pictures = function(picture_name)
				change_log:record_read("")
				return picture_name == "icon" and icon or nil
			end, size = function(available_width, available_height) return math.min(available_width or 960, 960), math.min(available_height or 560, 560) end, zoom = function(factor) if factor then plane:zoom_by(factor) else plane:reset_zoom() end end, serialize_state = function() return nil end, actions = way.no_actions, check_for_changes = way.do_nothing, reload = function(reload_callback)
				load(function(is_pack_now) reload_callback(not is_pack_now and "No longer a sound pack." or nil) end)
			end, key_moved = function(linux_code, is_down)
				local current_player = player
				if not linux_code then
					clicked_key = nil
					if current_player then
						current_player.release_keys_silently()
						current_player.stop_all_sounds()
					end
					return notify_change()
				end
				local key = key_places.by_linux_code[linux_code]
				if not key then return end
				if is_down then press_key(key.w3c_code) else release_key(key.w3c_code) end
			end, uses_key = function(key_event, has_key_events)
				local key_name = key_event.key_name
				-- Keys for navigation, the menu and closing keep their function.
				if key_event.is_ctrl_pressed or key_event.is_alt_pressed or key_event.is_super_pressed or key_name == "tab" or key_name == "escape" or key_name == "menu" or key_name == "f10" and key_event.is_shift_pressed then return false end
				local pressed_key = not has_key_events and not key_event.is_repeat and key_name and key_places.find_by_key_name(key_name)
				if pressed_key then
					press_key(pressed_key.w3c_code)
					-- This platform reports no key releases.
					if player then player.release_keys_silently() end
				end
				local focused_element = context.kept:get_focus()
				return not (focused_element and focused_element.path:find("files", 1, true) and (key_name == "enter" or key_name == "space"))
			end, close = function(close_callback)
				if not is_closed then
					is_closed = true
					stop_sounds()
					open_view_count = open_view_count - 1
					sound_output:set_kept_ready(open_view_count > 0)
				end
				close_callback()
			end } --: is(view, way.View)
			callback(view)
		end)
	end

	local pack_folder_viewer = { id = "sound_pack", supported_type_name = FOLDER_TYPE, open = function(context, callback)
		show(context, thing.strip_version(context.viewed_part.address), "as_folder", function(view)
			-- pdog.viewers.alternative_views reads the first bytes, which a folder doesn't have. `context` was created for this call only, so it can be changed.
			if view then context.begins = function(begins_callback) begins_callback(results.success("")) end end
			callback(view)
		end)
	end } --: is(pack_folder_viewer, way.Viewer)
	local pack_file_viewer = { id = "sound_pack_file", supported_type_name = FILE_TYPE, open = function(context, callback)
		context.begins(function(result)
			local archive_address = result.discriminator == "done" and result.value:sub(1, #ZIP_SIGNATURE) == ZIP_SIGNATURE and disk_addresses.inside_at_of(context.resource_client, thing.strip_version(context.resource.address)) or nil
			if not archive_address then return callback(nil) end
			show(context, archive_address, "as_archive", function(view)
				if view then return callback(view) end
				find_pack_folder(dependencies.file_byte_range_codec, context, archive_address, result.discriminator == "done" and result.value or "", function(inner_folder_address)
					if inner_folder_address then show(context, inner_folder_address, "as_archive", callback) else callback(nil) end
				end)
			end)
		end)
	end } --: is(pack_file_viewer, way.Viewer)
	local alternative_folder_view = { view_id = "folder", action = "as_folder", open = function(context, callback)
		context.saved_state, context.kept = also.saved_of(context, "folder"), context.kept:get_scoped_state("folder")
		dependencies.default_folder_viewer.open(context, callback)
	end, offers = function(_, _, offers_callback) offers_callback(true) end, shares = false, blocked = "", cant = "The folder can't be read.", is_initial_view = nil, kind = nil } --: is(alternative_folder_view, also.AlternativeView)
	return { pack_folder_viewer = pack_folder_viewer, pack_file_viewer = pack_file_viewer, alternative_folder_view = alternative_folder_view }
end

return M
