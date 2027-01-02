-- The Ways in which things are shown, in the order in which they're asked. This and pdog.startup.main are the places that know which there are.
--
--   ways({ sys, character_names, saving, settings, person, coloring, schemas, loading, families, model_way, unreadable, home, path_of, folder, above, picture_of, index_of, wave_color, log, properties }) -> list: the Ways. metadata: image.metadata.image_metadata. cropping: image.image_cropper. pixels_of(items, area): what is drawn over a picture (drawings.drawing), as a picture.
--     open(at, title): shows what is at an address. at_of_path(path) -> the address of a file or folder of the disk
--     things: pdog.address_resolution's. where_is(at) -> what a list says of where a thing is that is in no folder
--     wave_color(): the color of an audio file's waveform on a tile, as the look has it now (0xAARRGGBB); pdog.startup.main makes those tiles again when it changes
--     saving: a files.save_queue. letters(size): how text in a picture is written
--     repositories: of pdog.startup.repositories, or nil. text_help: of pdog.startup.text_assistance, or nil. run_way: of pdog.startup.script_runner, or nil. schemas, loading: of pdog.startup.schemas. families: of pdog.startup.fonts. unreadable: checks a background. folder(path): a folder of the disk. above(at): as pdog.board_files has it. picture_of(list, w, h): a picture of what is in a display list. index_of(path): its index, or nil
local image_orientation = require("image.orientation")
local abilities = require("computer.platform_interface")
local also = require("pdog.viewers.alternative_views")
local boards = require("boards.board")
local crop_files = require("image.image_cropper")
local declared_settings = require("pdog.settings_schema")
local display = require("draw.display_list")
local document_ways = require("pdog.viewers.data")
local drawn_document = require("pdog.drawn_document")
local elements = require("ui.elements")
local extension_ways = require("pdog.viewers.extension")
local executable_facts = require("executable_files.executable_metadata")
local facts = require("pdog.viewers.file_header")
local film_ways = require("pdog.viewers.video")
local films = require("video.video_reader")
local indexed = require("search.indexed_source")
local folders = require("folders.folder")
local left_out = require("folders.ignore_rules")
local layouts = require("text.layout")
local memories = require("bind.memory")
local moving_levels = require("pdog.audio_level_animation")
local names = require("unicode.character_names")
local one_playing = require("pdog.exclusive_playback")
local open_text = require("pdog.open_text")
local own_settings = require("pdog.settings")
local pixel_images = require("draw.pixel_image")
local pictures = require("image.image_reader")
--: local screenshot_draft_storages = require("image.screenshot_draft_storage")
local readings = require("image.metadata.image_metadata")
local repository_signs = require("pdog.repository_signs")
local results = require("results")
local savings = require("files.save_queue")
local set_properties = require("pdog.set_properties")
local sources = require("video.media_source")
local sound_spectrograms = require("pdog.sound_spectrograms")
local fields = require("ui.text_field")
local file_search = require("pdog.file_search")
local things_at = require("pdog.address_resolution")
local way = require("pdog.viewer")
local vrm = require("model_3d.vrm")
local weights = require("model_weights.model_weights")
local web_loading = require("pdog.web_loading")

--: extends(drawn_document.Fit, pictures.ImageSize)

--: Spectrograms = { tiles = sound_spectrograms.Service, look = Function({}, { String, String }) }
--: Ways = {
--:   list = List(way.Viewer),
--:   stage = one_playing.Stage,
--:   peaks_of = Function({ String, Optional(Function({}, {})) }, { Optional(films.WaveformPeaks), Boolean }),
--:   spectrograms = Spectrograms,
--:   metadata = readings.MetadataReader,
--:   cropping = crop_files.ImageCropper,
--:   pixels_of = Function({ List(boards.Item), image_orientation.ImageRectangle, Number }, { memories.UInt32s }),
--:   letters = Function({ Number }, { layouts.TextStyle }),
--:   blank = pixel_images.PixelImage,
--: }
--: Options = {
--:   sys = abilities.Computer,
--:   things = things_at.ThingsAt,
--:   where_is = Function({ String }, { String }),
--:   properties = Optional(set_properties.SetProperties),
--:   character_names = Function({}, { names.CharacterNames }),
--:   screenshot_draft_storage = Optional(screenshot_draft_storages.ScreenshotDraftStorage),
--:   saving = savings.SaveQueue,
--:   settings = own_settings.Settings,
--:   person = elements.UserPreferences,
--:   coloring = open_text.Coloring,
--:   schemas = document_ways.Schemas,
--:   loading = Optional(web_loading.Loading),
--:   families = Function({}, { List(document_ways.Family) }),
--:   model_way = Optional(way.Viewer),
--:   unreadable = Function({ String }, {}),
--:   home = String,
--:   path_of = Function({ String }, { Optional(String) }),
--:   folder = left_out.GetFolder,
--:   open = Function({ String, String }, {}),
--:   at_of_path = Function({ String }, { String }),
--:   index_of = Function({ String }, { Optional(file_search.Place) }),
--:   wave_color = Function({}, { Number }),
--:   log = Function({ String }, {}),
--:   shown_extensions = extension_ways.ExtensionsHere,
--:   run_way = Optional(way.Viewer),
--:   text_help = Optional(Function({ way.ViewerContext, fields.Field }, {})),
--:   repositories = Optional(repository_signs.Following),
--:   above = Function({ String }, { Optional(String) }),
--:   picture_of = Function({ display.DisplayList, Number, Number }, { pixel_images.PixelImage }),
--: }
--: is_data_type(Options)

return function(o)
	--: is(o, Options)
	local sys, settings, person, coloring, data_schemas, loading, font_families, model_way = o.sys, o.settings, o.person, o.coloring, o.schemas, o.loading, o.families, o.model_way
	local home, on_disk, disk, shipped = o.home, { path_of = o.path_of }, { at = o.folder }, require("pdog.default_configuration")
	local backgrounds = { check = o.unreadable }
	local pixels = sys.memory.UInt32s(1)
	pixels:set(0, 0)
	local blank = { pixels = pixels, width = 1, height = 1 } --: is(blank, pixel_images.PixelImage)
	-- Two by two squares, and as large as they are at most seen, so that their edges stay sharp (pixels).
	local CHECKER, checkers = 32, {} --: is(checkers, Map(String, pixel_images.PixelImage))
	local function checkers_of(one, other)
		--: is(one, Number); is(other, Number)
		--: returns(pixel_images.PixelImage)
		local key = one .. " " .. other
		local known = checkers[key]
		if known then return known end
		local px = sys.memory.UInt32s(CHECKER * CHECKER * 4)
		for y = 0, CHECKER * 2 - 1 do for x = 0, CHECKER * 2 - 1 do px:set(y * CHECKER * 2 + x, (x < CHECKER) == (y < CHECKER) and one or other) end end
		local made = { pixels = px, width = CHECKER * 2, height = CHECKER * 2 } --: is(made, pixel_images.PixelImage)
		checkers[key] = made
		return made
	end
	-- Files with the name of a film and an ending of subtitles, also with something in between, such as a language.
	local SUBTITLES = { srt = true, ass = true, ssa = true, vtt = true } --: is(SUBTITLES, Set(String))
	local function subtitles_beside(path)
		--: is(path, String)
		--: returns(List(film_ways.Beside))
		local folder, name = path:match("^(.*)/([^/]*)$")
		local stem, out = name and name:match("^(.+)%.[^.]*$"), {}
		--: is(out, List(film_ways.Beside))
		if not folder or not stem then return out end
		for _, one in ipairs(sys.files.list_directory(folder == "" and "/" or folder) or {}) do
			local ending = one.name:sub(1, #stem + 1) == stem .. "." and one.name:match("%.([^.]+)$")
			if ending and one.name ~= name and SUBTITLES[ending:lower()] then out[#out + 1] = { path = folder .. "/" .. one.name, name = one.name, tag = one.name:sub(#stem + 2, -#ending - 2) } end
		end
		table.sort(out, function(a, b) return a.name < b.name end)
		return out
	end
	local function open_picture_from_source(from, told)
		--: is(from, sources.MediaSource); is(told, pictures.ImageOpenedCallback)
		--: returns(pictures.Request)
		return sys.open_image_source(from, told, nil)
	end
	-- A screenshot that was just taken is shown before its file is encoded.
	local screenshot_draft_storage = o.screenshot_draft_storage
	local open_picture = screenshot_draft_storage and screenshot_draft_storage.wrap_image_opener_for_screenshot_placeholders(open_picture_from_source) or open_picture_from_source
	local metadata = require("image.metadata.image_metadata").create_metadata_reader({ memory = sys.memory, open = open_picture, create_png_chunk = require("draw.png_chunk").create_encoder(sys.memory).encode_chunk,
		flattened_image_reader = require("image.flattened_reading").create_flattened_image_reader({ now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds, memory = sys.memory }) })
	local executables = executable_facts.new({ file_exists = function(path) return sys.files.status(path) ~= nil end })
	local properties = require("pdog.file_properties").chain({ pictures = metadata.property_reader, executables = executables, memory = sys.memory })
	-- What the columns of folders say of what is inside files, of folders on the disk: from the folder's index where it has read the file, else read a few files at a time and saved
	-- beside the indexes, which only this user can read, as it has names of files.
	local read_names = require("pdog.list_sorting").read_names(require("pdog.list_sorting").FOLDER)
	local cache = sys.find_app_folder_path("cache")
	local values_at = cache and sys.files.create_private_directories(cache .. "/columns") and cache .. "/columns/values" or nil
	local disk_worker_tasks, changes = require("files.disk_worker_tasks"), require("search.change_detection")
	-- The stamp that an index has of the file with this mark of a listing, if it's as it is now; "": the mark isn't a file's status on a disk, or the file is too new for a stamp.
	local function stamp_of(mark, unix_seconds)
		--: is(mark, String); is(unix_seconds, Number)
		--: returns(String)
		local worked, status = pcall(function() return (disk_worker_tasks.status_from_text(mark)) end)
		if not worked then status = nil end
		if not status or status.file_type ~= "file" then return "" end
		return changes.stamp_from_metadata(status.mtime + status.mtime_nsec / 1e9, status.size, disk_worker_tasks.version_from_status(status), unix_seconds)
	end
	local values = require("files.file_property_cache").create_file_property_cache({ event_loop = { now_ms = sys.now_ms, schedule = sys.schedule }, reader = properties, property_names = read_names, max_concurrent_reads = 4, max_cached_files = 100000, max_saved_files = 20000, find_file = function(at, name, give)
		local path = on_disk.path_of(at)
		if not path then return give(nil) end
		disk.at(path).find_entry_by_name(name, function(found)
			--: is(found, results.Result(Optional(folders.Entry)))
			local entry = found.discriminator == "done" and found.value or nil
			give(entry and entry.discriminator == "file" and entry.file or nil)
		end)
	end, read_indexed_properties = function(at, wanted, told)
		local path = on_disk.path_of(at)
		local place = path and o.index_of(path)
		if not place then return told(nil) end
		local paths, stamps, now = {}, {}, sys.now_unix_seconds()
		for i, one in ipairs(wanted) do paths[i], stamps[i] = one.name, stamp_of(one.version_tag, now) end
		place.index.read_indexed_items(place.below, paths, read_names, function(known)
			if known.discriminator ~= "done" then return told(nil) end
			local found = {}
			for i, one in ipairs(known.value) do if stamps[i] ~= "" and one.stamp == stamps[i] then found[i] = one.properties end end
			told(found)
		end)
	end, cache_storage = values_at and { read = function() return o.saving.read(values_at) end, write = function(bytes) o.saving.replace(values_at, bytes, function() end) end } or nil })
	-- What a film's container says (video.container_metadata), of a file of the disk.
	local function film_facts(at, told)
		local path = on_disk.path_of(at)
		local file = path and sys.files.open_file_for_reading(path)
		local size = file and file:size()
		if not file or not size then
			if file then file:close() end
			return told(nil)
		end
		require("video.container_metadata").read_metadata(size, function(from, count, give)
			local view = file:read_at(from, count)
			give(view and view:text(0, view:size()) or "")
		end, function(found)
			file:close()
			told(found)
		end)
	end
	-- The sound's settings. The output multiplies everything by the master volume, also what plays already.
	local function sound_now() return settings.now().sound end
	local volumes = { first = function() return sound_now().default_volume_percent.value / 100 end, master = function() return sound_now().master_volume_percent.value / 100 end,
		set_master = function(volume) settings.change({ sound_now().master_volume_percent.create_change(math.floor(volume * 100 + 0.5)) }) end,
		set_first = function(volume) settings.change({ sound_now().default_volume_percent.create_change(math.floor(volume * 100 + 0.5)) }) end }
	--: is(volumes, film_ways.Volumes)
	if sys.sound_output_device then
		settings.follow(function(now)
			sys.sound_output_device:set_master_volume(now.sound.master_volume_percent.value / 100)
			return {}
		end)
	end
	local stage = require("pdog.exclusive_playback").new()
	local bus = sys.connect_dbus
	require("pdog.startup.media_controls")({ stage = stage, path_of = on_disk.path_of, bus = bus and function() return bus("session") end or nil, wake = sys.schedule, now_ms = sys.now_ms, now_unix_seconds = sys.now_unix_seconds })
	-- What moves with the sound that plays (pdog.audio_level_animation).
	local function sound_display()
		--: returns(moving_levels.Display)
		local now = sound_now()
		return { visualization_type = moving_levels.visualization_type_from_settings(now.visualization.value, now.spectrum_shape.value), bars = now.spectrum_bars.value, scale = now.spectrum_scale.value, fall_ms = now.spectrum_fall_ms.value, hold_ms = now.spectrum_hold_ms.value }
	end
	local function show_sound(kind)
		local visualization, shape = moving_levels.settings_of(kind)
		local now = sound_now()
		settings.change(shape and { now.visualization.create_change(visualization), now.spectrum_shape.create_change(shape) } or { now.visualization.create_change(visualization) })
	end
	local sound_peaks = require("pdog.sound_peaks").new({ open = sys.open_video, files = sys.files, memory = sys.memory, place_of = sys.get_storage_properties, cache = cache, most_bytes = function() return sound_now().max_waveform_cache_mebibytes.value * 1048576 end, now_unix_seconds = sys.now_unix_seconds, log = o.log })
	local sound_voices = require("pdog.sound_voices")({ peaks = sound_peaks.wave, open = sys.open_video, play = sys.play_video, path_of = on_disk.path_of, facts = film_facts, first_volume = volumes.first, after = function() return sound_now().after_playing.value end, display = sound_display, show = show_sound })
	-- How files of this format open; nil: by size.
	local function view_of(format)
		--: is(format, String)
		--: returns(Optional(String))
		local one = settings.now().default_view[format]
		return one and one.value
	end
	-- An audio file's spectrogram is another view in its window; its rows and colors are the settings'.
	local spectrogram_tiles = require("pdog.sound_spectrograms").new({ memory = sys.memory, now_ms = sys.now_ms, wake = sys.schedule })
	local function spectrogram_look()
		local now = sound_now()
		return now.spectrogram_scale.value, now.spectrogram_colors.value
	end
	local spectrograms = require("pdog.viewers.spectrogram")({ tiles = spectrogram_tiles, look = spectrogram_look, path_of = on_disk.path_of, peaks_of = sound_peaks.of, view_of = function() return view_of("audio") end })
	settings.follow(function()
		spectrograms.restyle()
		return {}
	end)
	local cropping = require("image.image_cropper").create_image_cropper({ memory = sys.memory, metadata_reader = metadata, now_ms = sys.now_ms, schedule = sys.schedule, get_jpeg_quality = function() return settings.now().edited_jpeg_quality.value end, image_encoder = sys.image_encoder })
	--: is(cropping, crop_files.ImageCropper)
	local screenshot_storage = o.screenshot_draft_storage
	if screenshot_storage then
		local crop_image_file = cropping.crop_image
		cropping = { parse_croppable_jpeg = cropping.parse_croppable_jpeg, get_lossless_crop_grid = cropping.get_lossless_crop_grid, is_jpeg = cropping.is_jpeg, list_additional_formats = cropping.list_additional_formats, crop_image = function(request, cropped)
			local bmp_bytes = screenshot_storage.find_unencoded_screenshot_bmp(request.source_bytes)
			if not bmp_bytes then return crop_image_file(request, cropped) end
			return crop_image_file({ part_dimensions = request.part_dimensions, source_image = request.source_image, source_bytes = bmp_bytes, crop_rectangle = request.crop_rectangle, output_format = request.output_format, quality = request.quality, should_remove_hidden_data = request.should_remove_hidden_data, uses_fast_png_compression = request.uses_fast_png_compression, render_overlay = request.render_overlay }, cropped)
		end }
	end
	-- Without the size of the interface: a picture has its own.
	local function letters(size)
		--: is(size, Number)
		--: returns(layouts.TextStyle)
		return { fonts = person.get_text_style(16).fonts, size = size }
	end
	local function pixels_of(items, area, by)
		--: is(items, List(boards.Item)); is(area, image_orientation.ImageRectangle); is(by, Number)
		--: returns(memories.UInt32s)
		return require("drawings.drawing_pixels").render_drawing_pixels(sys.memory, sys.glyphs, items, { x = area.x, y = area.y, width = area.width, height = area.height }, by, letters)
	end
	local pdf_fonts = require("pdf.fonts")()
	local document_drawing = require("pdog.drawn_document")({ tools = { now_ms = sys.now_ms, schedule = sys.schedule, memory = sys.memory, now_unix_seconds = sys.now_unix_seconds }, colorer = coloring.colorer, languages = function() return sys.syntax_languages end,
		path_of = on_disk.path_of, screen = function() return { width = 1920, height = 1080, device_pixel_ratio = 1 } end, web = loading and loading.drawn or nil, read_picture = function(path, fit, done)
			-- Never a device or a pipe, which a document from somebody else could name.
			local about = sys.files.status(path)
			if not about or about.file_type ~= "file" then return done(nil, "No file at this path.") end
			sys.read_image({ path = path }, { max_output_size = fit }, function(image, why) done(image, why) end)
		end, picture_of = function(bytes, fit, done) sys.read_image({ bytes = bytes }, { max_output_size = fit }, function(image, why) done(image, why) end) end })
	local data_way = require("pdog.viewers.data")({ now_ms = sys.now_ms, schedule = sys.schedule }, coloring, view_of, data_schemas, font_families, document_drawing)
	local text_way = require("pdog.viewers.text")(coloring, o.text_help, require("pdog.caret_description"))
	local document_way = require("pdog.viewers.document").new({ text = text_way, find_default_view = view_of, web = loading and loading.way or nil, drawing = document_drawing })
	-- A character card and a chat are other views of the file that they are in, the image or the data, in the same window.
	local card, chat = require("pdog.viewers.character_card")({ document = document_way, view_of = view_of }), require("pdog.viewers.chat")({ document = document_way, view_of = view_of })
	local weights_ways = require("pdog.viewers.file_header")({ id = "weights", data = data_way, reading = { is_named = weights.is_named, matches = weights.matches, show = weights.read_json_view } })
	-- The largest icon of a Windows program, decoded where images are.
	local executable_ways = require("pdog.viewers.file_header")({ id = "executable", data = data_way, reading = { is_named = executables.is_named, matches = executables.matches, show = executables.read_json_view, icon = executables.icon }, picture_of = function(bytes, side, told)
		sys.read_image({ bytes = bytes }, { max_output_size = { width = side, height = side } }, function(image) told(image) end)
	end })
	-- A VRM avatar: what it says about itself, and the thumbnail that it carries, decoded where images are.
	local avatars = { is_named = vrm.is_named, matches = vrm.matches, show = vrm.read_metadata_json, icon = vrm.icon } --: is(avatars, facts.Reading)
	-- A .glb can be an avatar too. Only the file of a window is looked at for that, once, as it's read while the window waits; one that isn't on a disk isn't.
	local is_avatar, avatars_known = {}, 0 --: is(is_avatar, Map(String, Boolean))
	local avatar_ways = require("pdog.viewers.file_header")({ id = "avatar", data = data_way, reading = avatars, picture_of = function(bytes, side, told)
		sys.read_image({ bytes = bytes }, { max_output_size = { width = side, height = side } }, function(image) told(image) end)
	end, also_fits = function(name, at)
		if not name:lower():find("%.glb$") then return false end
		local known = is_avatar[at]
		if known ~= nil then return known end
		local path = on_disk.path_of(at)
		local file = path and sys.files.find_file_type(path) == "file" and sys.files.open_file_for_reading(path)
		local begins = file and file:read(vrm.LOOKED) or ""
		if file then file:close() end
		if avatars_known >= 1000 then is_avatar, avatars_known = {}, 0 end
		local is_one = vrm.is_avatar(begins)
		is_avatar[at], avatars_known = is_one, avatars_known + 1
		return is_one
	end })
	-- In a list, the avatar's own thumbnail stands for it, and the model is only drawn for one that has none: reading and drawing an avatar takes
	-- far longer than decoding one image (docs/models.md, "Avatars (VRM)").
	local carried_small = avatar_ways.shown.create_thumbnail
	if model_way and carried_small then
		local drawn_small = model_way.create_thumbnail
		model_way.create_thumbnail = function(begins, read, side, told, of)
			if not drawn_small or not avatars.is_named(of.name) then return drawn_small and drawn_small(begins, read, side, told, of) or told(nil) end
			carried_small(begins, read, side, function(found)
				if found then return told(found) end
				drawn_small(begins, read, side, told, of)
			end, of)
		end
	end
	local properties_set = o.properties
	local folder_way = require("pdog.viewers.folder")({ blank = blank, values = values, most_read = function() return settings.now().most_files_read_to_sort.value end, search = require("pdog.finding_in_files")({ search = require("pdog.file_search").new({ most_bytes = require("pdog.open_text").MOST_BYTES, tools = { now_ms = sys.now_ms, schedule = sys.schedule }, folder = disk.at, index = function(path) return o.index_of(path) end }), coloring = coloring }), draw_table = function(first, small)
		local grid = require("ui.grid").new({ event_loop = { now_ms = sys.now_ms, schedule = sys.schedule }, table = first, is_thumbnail = true })
		return require("ui.grid_view").new(grid, { user_preferences = small.person, ui_state = small.kept, accessible_name = small.key, thumbnail_options = { text_size_px = small.size, height_px = small.height_px, corner_radius_px = small.get_theme().corner_radii_px.control * 0.5 }, get_colors = function() return small.get_theme().cells end })
	end }, sound_voices, stage, o.repositories, properties_set and require("pdog.property_columns").create_property_columns_provider({ names = properties_set.names, kind_of = properties_set.kind_of, of = properties_set.of, follow = properties_set.follow, key_of = properties_set.key_of, suggest = properties_set.suggest(false, nil).suggest }))
	local archive_way = require("pdog.viewers.archive")({ folder = folder_way })
	-- An image with layers is an archive as well, and opens as its flattened image.
	local flattened = require("image.flattened")
	local LAYERED = { id = "layered_image", value = "archive", label = "layered image" } --: is(LAYERED, also.Kind)
	local contents = archive_way.other(function(begins) return flattened.find_format_by_first_bytes(begins) ~= nil end, function() return LAYERED end, function() return view_of("layered_image") == "archive" end)
	-- An image that is a text has more formats than SVG, which is the one with a setting.
	local SVG = { id = "svg", value = "text", label = "SVG" } --: is(SVG, also.Kind)
	local function svg_of(around)
		--: is(around, way.ViewerContext)
		--: returns(Optional(also.Kind))
		return require("files.file_categories").file_extension_from_name(around.resource.name) == "svg" and SVG or nil
	end
	local font_folder = sys.user_font_folder_path
	local sound_packs = require("pdog.viewers.sound_pack").new({ sound_output = sys.sound_output_device, pack_sound_decoder = { open_sound_file = sys.open_video, allocate_floats = sys.memory.Floats }, generate_random_bytes = sys.random_bytes, default_folder_viewer = folder_way, decode_pack_icon = function(bytes, side, told)
		sys.read_image({ bytes = bytes }, { max_output_size = { width = side, height = side } }, function(image) told(image) end)
	end })
	local extension_views = extension_ways.new(o.shown_extensions, document_way, require("pdog.startup.extensions").AT)
	local ways = {
		-- A folder that is a sound pack is still a folder as well.
		also.new(sound_packs.pack_folder_viewer, { alternative_views = { sound_packs.alternative_folder_view }, return_action_id = "as_sound_pack" }),
		folder_way,
		also.new(require("pdog.viewers.image")({ checkers = checkers_of, opener = require("pdog.opening_images")({ open = open_picture, read = sys.read_image, png = require("draw.png_encoder")(sys.memory), reading = metadata, cropping = cropping, pixels = pixels_of, memory = sys.memory, home = home, unreadable = backgrounds.check }), draw = { palette = shipped.palette, new_id = function() return require("boards.random_ids")(sys.random_bytes) end } }), { alternative_views = { also.text(text_way, svg_of, function(around) return svg_of(around) ~= nil and view_of("svg") == "text" end), card, contents }, return_action_id = "as_picture" }),
		require("pdog.viewers.pdf").new(require("pdog.opening_pdf")({ pdf = sys.pdf_support, path_of = on_disk.path_of, network = sys.network, saving = o.saving, tools = { now_ms = sys.now_ms, schedule = sys.schedule, memory = sys.memory }, screen = function() return { w = 1920, h = 1080, density = 1 } end,
			fonts = function() return pdf_fonts(person.get_text_style(16).fonts) end })),
		require("pdog.viewers.font").new(require("pdog.opening_fonts")({ reader = sys.font_reader, path_of = on_disk.path_of, names = o.character_names }), font_folder and require("pdog.installing_fonts").new({ files = sys.files, home = home, folder = font_folder, files_of = sys.fonts.list_font_paths, path_of = on_disk.path_of }) or nil),
		also.new(require("pdog.viewers.video")({ shared = spectrograms.plays, peaks = sound_peaks.wave, peaks_of = sound_peaks.of, wave_color = o.wave_color, stage = stage, display = sound_display, show = show_sound, open = sys.open_video, play = sys.play_video, memory = sys.memory, takes_planes = sys.gpu_selector and sys.gpu_selector.is_gpu_rendering, path_of = on_disk.path_of, facts = film_facts, volumes = volumes, beside = subtitles_beside, small = function(from, side, told)
			sys.read_image(from, { max_output_size = { width = side, height = side } }, function(image) told(image) end)
		end }), { alternative_views = { spectrograms.other }, return_action_id = "as_player" }),
		require("pdog.viewers.table")({ tools = { now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds, memory = sys.memory }, open_database = sys.open_database, path_of = on_disk.path_of, coloring = coloring, view_of = view_of }),
		-- Before the Way for data: a safetensors file begins with JSON, though it isn't named as one.
		weights_ways.shown,
		-- Only reached where models can't be drawn, or this one can't.
		avatar_ways.shown,
		also.new(data_way, { alternative_views = { card, chat }, return_action_id = "as_structure" }),
		require("pdog.viewers.metadata")({ reading = metadata, read_font = require("font.font_metadata").create_font_metadata_reader({ reader = sys.font_reader, path_from_address = on_disk.path_of, get_character_names = o.character_names }), data = data_way, set = properties_set and properties_set.of }),
		weights_ways.asked,
		avatar_ways.asked,
		executable_ways.asked,
		o.run_way,
		require("pdog.viewers.link")(),
		document_way,
		text_way,
		require("pdog.viewers.list")({ blank = blank, search = nil, draw_table = nil }, { id = "programs", shows = "processes.program_rows.Listing", row = "processes.program_rows.Row", kind = require("pdog.list_types").programs, labels = shipped.list_labels.programs or {} }),
		-- A row of such a list, opened: one Way for all kinds, as the list's is.
		require("pdog.viewers.list_row")({ id = "program", shows = "processes.program_rows.Row", kind = require("pdog.list_types").programs, gone = "no longer running", data = data_way, leaves_out = { "title" }, parent = { property = "parent_key", label = "Started by", opens = "Open the program that started it" } }),
		require("pdog.viewers.list")({ blank = blank, search = nil, draw_table = nil }, { id = "services", shows = "schedules.service_rows.Listing", row = "schedules.service_rows.Row", kind = require("pdog.list_types").services, labels = shipped.list_labels.services or {} }),
		require("pdog.viewers.list_row")({ id = "service", shows = "schedules.service_rows.Row", kind = require("pdog.list_types").services, gone = "no longer exists", data = data_way, leaves_out = { "title" }, parent = nil }),
		require("pdog.viewers.sound_connections")(require("pdog.startup.sound_connections").get_viewer_options(sys), nil),
		require("pdog.viewers.list")({ blank = blank, search = nil, draw_table = nil }, { id = "sounds", shows = "pdog.sound_rows.Listing", row = "pdog.sound_rows.Row", kind = require("pdog.list_types").sounds, labels = shipped.list_labels.sounds or {} }),
		-- A row of that list, opened: the view with the row's thing chosen.
		require("pdog.viewers.sound_connections")(require("pdog.startup.sound_connections").get_viewer_options(sys), { id = "sound_row", shows = "pdog.sound_rows.Row", at = require("pdog.startup.sound_connections").AT, thing_key = function(at)
			local _, key = require("pdog.resource").split_entry_address(at)
			return key and require("pdog.sound_stream_list").thing_key(key) or nil
		end }),
		-- The trash: its items are files and folders, so they open by the Ways above.
		require("pdog.viewers.trash")({ blank = blank, search = nil, draw_table = nil }, { id = "trash", shows = "files.trash_rows.TrashListing", kind = require("pdog.list_types").trash, labels = shipped.list_labels.trash or {}, origin = require("files.trash_rows").ORIGIN,
			-- As paths are written elsewhere: the home folder as "~".
			shown = function(path) return path == home and "~" or path:sub(1, #home + 1) == home .. "/" and "~" .. path:sub(#home + 1) or path end }),
		-- What a saved search finds, by the same Way: files and folders where they are, anything else as what is at its address.
		require("pdog.viewers.trash")({ blank = blank, search = nil, draw_table = nil }, { id = "saved_search", shows = "pdog.search_rows.Listing", kind = require("pdog.list_types").saved_search, labels = shipped.list_labels.saved_search or {}, elsewhere = { things = o.things, where = o.where_is },
			shown = function(path) return path == home and "~" or path:sub(1, #home + 1) == home .. "/" and "~" .. path:sub(#home + 1) or path end }),
		require("pdog.viewers.list")({ blank = blank, search = nil, draw_table = nil }, { id = "history", shows = "pdog.history_rows.Listing", row = "pdog.history_rows.Row", kind = require("pdog.list_types").history, labels = shipped.list_labels.history or {} }),
		require("pdog.viewers.list_row")({ id = "history_step", shows = "pdog.history_rows.Row", kind = require("pdog.list_types").history, gone = "no longer in the history", data = data_way, leaves_out = { "title", "order" }, parent = nil }),
		require("pdog.viewers.list")({ blank = blank, search = nil, draw_table = nil }, { id = "software", shows = "packages.installed_software_rows.InstalledSoftwareListing", row = "packages.installed_software_rows.InstalledSoftwareRow", kind = require("pdog.list_types").software, labels = shipped.list_labels.software or {} }),
		require("pdog.viewers.installed_software")({ id = "software_row", shows = "packages.installed_software_rows.InstalledSoftwareRow", kind = require("pdog.list_types").software, document = document_way, running_at = "programs", open = o.open, at_of_path = o.at_of_path,
			read_icon = function(path, side, told) sys.read_image({ path = path }, { max_output_size = { width = side, height = side } }, function(image) told(image) end) end }),
		require("pdog.viewers.list")({ blank = blank, search = nil, draw_table = nil }, { id = "drives", shows = "disks.drive_rows.Listing", row = "disks.drive_rows.Row", kind = require("pdog.list_types").drives, labels = shipped.list_labels.drives or {}, is_place = true }),
		-- A row of that list is opened as its folder (pdog.program's lead); this shows what is known of it where it's opened as itself, such as a window from the last run.
		require("pdog.viewers.list_row")({ id = "drive", shows = "disks.drive_rows.Row", kind = require("pdog.list_types").drives, gone = "no longer connected", data = data_way, leaves_out = { "title" }, parent = nil }),
		require("pdog.viewers.list")({ blank = blank, search = nil, draw_table = nil }, { id = "extensions", shows = "search.item_list.Listing", row = "search.item_list.Row", kind = require("pdog.list_types").extensions, labels = shipped.list_labels.extensions or {} }),
		extension_views.of_rows,
		-- A .vsix file is also the ZIP archive that it is.
		also.new(extension_views.of_files, { alternative_views = { archive_way.other(function(begins) return begins:sub(1, 2) == "PK" end, nil, nil) }, return_action_id = "as_extension" }),
		require("pdog.viewers.fallback")(),
	}
	-- After the Way for texts, so that a text isn't looked through for an archive each time it opens.
	table.insert(ways, #ways, also.new(sound_packs.pack_file_viewer, { alternative_views = { archive_way.other(function() return true end, nil, nil) }, return_action_id = "as_sound_pack" }))
	table.insert(ways, #ways, archive_way.way)
	-- After the Way for archives: a program that unpacks itself opens as what is in it.
	table.insert(ways, #ways, executable_ways.shown)
	-- Before the Way for data, which would show them as JSON.
	local opening_boards = require("pdog.opening_boards")
	table.insert(ways, 5, require("pdog.viewers.board").new({ text = text_way, find_default_view = view_of, find_parent_folder_address = o.above, opener = opening_boards.new({
		tools = { now_ms = sys.now_ms, schedule = sys.schedule, collect_for = sys.collect_garbage_for_ms },
		random_bytes = sys.random_bytes, palette = shipped.palette,
		readers = opening_boards.readers({ now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds, random_bytes = sys.random_bytes }),
		font = letters, kind = function(path) return sys.files.find_file_type(path) end, read_file = function(path) return (sys.files.read_file(path)) end,
		read_picture = function(bytes, side, done) sys.read_image({ bytes = bytes }, { max_output_size = { width = side, height = side } }, function(image, why) done(image, why) end) end,
		picture_of = o.picture_of, things = o.things,
	}) }))
	-- Before the Way for tables and data, which would show a .gltf as JSON.
	if model_way then table.insert(ways, 5, model_way) end
	local out = { list = ways, stage = stage, peaks_of = sound_peaks.of, spectrograms = { tiles = spectrogram_tiles, look = spectrogram_look }, metadata = { read_metadata = metadata.read_metadata, property_reader = properties }, cropping = cropping, pixels_of = pixels_of, letters = letters, blank = blank } --: is(out, Ways)
	return out
end
