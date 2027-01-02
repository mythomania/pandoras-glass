-- How the parts of a data file of GameMaker (data.win) are laid out. There is no specification: this follows how UndertaleModTool reads them
-- (github.com/UnderminersTeam/UndertaleModTool, UndertaleModLib/UndertaleChunks.cs and Models).
--
-- A data file often has an older version in it than the one that made it. So for each chunk, layout_version_candidates are the versions in which its layout
-- changed, and game_engine_files.game_maker_data_chunk finds out which of them the bytes of the chunk have.
local json = require("web.json")
local results = require("results")

local M = {}

-- "u" is unsigned, "i" signed, "f" floating-point, with the number of bits. "boolean": 32 bits. 64-bit integers are texts with decimal digits.
--: DataNumberEncoding = OneOf("u8", "u16", "i16", "u32", "i32", "u64", "i64", "f32", "boolean")
-- layout_version_number: M.create_version_number(). is_long_term_support: The version of 2022 that was maintained for years lacks some of what newer ones have.
-- read_fields: Those that were already read, of the record in which the layout is.
--: DataLayoutContext = { layout_version_number = Number, is_long_term_support = Boolean, code_format_version = Number, engine_build_number = Number, read_fields = Map(String, json.Json) }

-- What reads the bytes of a chunk from its current position on. All positions are offsets in the data file.
-- peek_data_number(number_encoding): Without moving the position.
-- align_read_position(): Moves it to the next multiple of 4, if it isn't at one.
-- claim_shared_bytes(start, byte_count): These are content too, and several items can have them.
-- get_item_end(): Where the next item of the list begins, or the chunk ends.
-- fail_as_other_layout(): The chunk doesn't have the layout that is being tried.
local DataChunkCursor = {} --: is_interface(DataChunkCursor)
function DataChunkCursor.read_data_number(number_encoding)
	--: is(number_encoding, DataNumberEncoding)
	--: returns(Number)
end
function DataChunkCursor.peek_data_number(peeked_number_encoding)
	--: is(peeked_number_encoding, DataNumberEncoding)
	--: returns(Number)
end
function DataChunkCursor.get_read_position()
	--: returns(Number)
end
function DataChunkCursor.align_read_position()
	--: returns()
end
function DataChunkCursor.claim_shared_bytes(shared_start_byte, shared_byte_count)
	--: is(shared_start_byte, Number); is(shared_byte_count, Number)
	--: returns()
end
function DataChunkCursor.get_item_end()
	--: returns(Number)
end
function DataChunkCursor.fail_as_other_layout()
	--: returns()
end
M.DataChunkCursor = DataChunkCursor

-- "text": The address of a string, or 0. "pointer": The address of something in the same chunk, or 0. "pointer list": A count, the addresses of the items, and the
-- items. "list": A count and the items. "byte range": Its value is where the bytes are. "unread": All until the next item, which this doesn't read.
-- "address of following data": Where the contents of files begin, behind everything else in the chunk, or 0.
--: DataLayout = OneOf(
--:   { discriminator = "number", number_encoding = DataNumberEncoding },
--:   { discriminator = "text" },
--:   { discriminator = "record", record_layout_fields = List(DataLayoutField) },
--:   { discriminator = "list", has_16_bit_count = Boolean, list_item_layout = DataLayout },
--:   { discriminator = "pointer list", pointed_item_layout = DataLayout },
--:   { discriminator = "pointer", pointer_target_layout = DataLayout },
--:   { discriminator = "repeated", repeated_layout = DataLayout, find_repetition_count = Function({ DataLayoutContext, DataChunkCursor }, { Number }) },
--:   { discriminator = "byte range", find_range_byte_count = Function({ DataLayoutContext }, { Number }) },
--:   { discriminator = "choice", choose_layout = Function({ DataLayoutContext, DataChunkCursor }, { Optional(DataLayout) }) },
--:   { discriminator = "unread", unread_data_description = String },
--:   { discriminator = "address of following data" },
--:   { discriminator = "special", read_special_value = Function({ DataLayoutContext, DataChunkCursor }, { json.Json }) }
--: )
--: is_data_type(DataLayout)
-- find_is_present: nil if the field is always there.
--: DataLayoutField = { layout_field_name = String, field_layout = DataLayout, find_is_present = Optional(Function({ DataLayoutContext }, { Boolean })) }
--: is_data_type(DataLayoutField)
--: ChunkLayout = { chunk_root_layout = DataLayout, layout_version_candidates = List(Number) }

-- loaded_chunk_bytes: The chunk, or its beginning if the rest only has the contents of files. first_chunk_byte_offset: Its offset in the data file.
-- find_string_at_address(address): nil if there is no string.
-- minimum_version_number: The data file was probably made by this version or a newer one.
-- can_be_long_term_support: Whether the data file lacks the chunks that the version with long-term support doesn't have.
--: DataChunkSource = {
--:   loaded_chunk_bytes = String, first_chunk_byte_offset = Number, full_chunk_byte_count = Number, find_string_at_address = Function({ Number }, { Optional(String) }), source_code_format_version = Number, source_engine_build_number = Number,
--:   minimum_version_number = Number, can_be_long_term_support = Boolean
--: }
--: is_data_type(DataChunkSource)
-- chunk_value: Records are objects, and lists are lists. Addresses of records are replaced by the records, so that null is one that the data file doesn't have. 64-bit integers are
--   texts with their decimal digits, as are numbers that aren't finite ("NaN", "Infinity" and "-Infinity"). Texts are usually UTF-8. Ranges of bytes, such as images, are objects with
--   "range_start_byte" and "range_byte_count".
-- chunk_data_losses: What chunk_value lacks.
--: ReadDataChunk = { chunk_value = json.Json, chunk_data_losses = List(results.DataLoss) }
-- Returns nil and the reason if the chunk can't be read. Calls the last argument at least every few milliseconds, as in results.RunInSlices.
--: ReadDataChunkWithLayout = Function({ DataChunkSource, ChunkLayout, Function({}, {}) }, { Optional(ReadDataChunk), String })

-- Versions can be compared as numbers.
function M.create_version_number(major, minor, release, build)
	--: is(major, Number); is(minor, Optional(Number)); is(release, Optional(Number)); is(build, Optional(Number))
	--: returns(Number)
	return ((major * 1000 + (minor or 0)) * 1000 + (release or 0)) * 100000 + (build or 0)
end
local version = M.create_version_number

-- Building layouts --------------------------------------------------------------------------------

local function number(number_encoding)
	--: is(number_encoding, DataNumberEncoding)
	--: returns(DataLayout)
	return { discriminator = "number", number_encoding = number_encoding }
end
local u8, u16, i16, u32, i32, u64, i64, f32, boolean = number("u8"), number("u16"), number("i16"), number("u32"), number("i32"), number("u64"), number("i64"), number("f32"), number("boolean")
local text, following_data = { discriminator = "text" }, { discriminator = "address of following data" } --: is(text, DataLayout); is(following_data, DataLayout)

local function field(layout_field_name, field_layout, find_is_present)
	--: is(layout_field_name, String); is(field_layout, DataLayout); is(find_is_present, Optional(Function({ DataLayoutContext }, { Boolean })))
	--: returns(DataLayoutField)
	return { layout_field_name = layout_field_name, field_layout = field_layout, find_is_present = find_is_present }
end
local function record(record_layout_fields)
	--: is(record_layout_fields, List(DataLayoutField))
	--: returns(DataLayout)
	return { discriminator = "record", record_layout_fields = record_layout_fields }
end
local function list(list_item_layout)
	--: is(list_item_layout, DataLayout)
	--: returns(DataLayout)
	return { discriminator = "list", has_16_bit_count = false, list_item_layout = list_item_layout }
end
local function pointer_list(pointed_item_layout)
	--: is(pointed_item_layout, DataLayout)
	--: returns(DataLayout)
	return { discriminator = "pointer list", pointed_item_layout = pointed_item_layout }
end
local function pointer(pointer_target_layout)
	--: is(pointer_target_layout, DataLayout)
	--: returns(DataLayout)
	return { discriminator = "pointer", pointer_target_layout = pointer_target_layout }
end
local function repeated(repeated_layout, find_repetition_count)
	--: is(repeated_layout, DataLayout); is(find_repetition_count, Function({ DataLayoutContext, DataChunkCursor }, { Number }))
	--: returns(DataLayout)
	return { discriminator = "repeated", repeated_layout = repeated_layout, find_repetition_count = find_repetition_count }
end
local function byte_range(find_range_byte_count)
	--: is(find_range_byte_count, Function({ DataLayoutContext }, { Number }))
	--: returns(DataLayout)
	return { discriminator = "byte range", find_range_byte_count = find_range_byte_count }
end
local function choice(choose_layout)
	--: is(choose_layout, Function({ DataLayoutContext, DataChunkCursor }, { Optional(DataLayout) }))
	--: returns(DataLayout)
	return { discriminator = "choice", choose_layout = choose_layout }
end
local function unread(unread_data_description)
	--: is(unread_data_description, String)
	--: returns(DataLayout)
	return { discriminator = "unread", unread_data_description = unread_data_description }
end
local function special(read_special_value)
	--: is(read_special_value, Function({ DataLayoutContext, DataChunkCursor }, { json.Json }))
	--: returns(DataLayout)
	return { discriminator = "special", read_special_value = read_special_value }
end

local function since(first_version_number)
	--: is(first_version_number, Number)
	--: returns(Function({ DataLayoutContext }, { Boolean }))
	return function(context) return context.layout_version_number >= first_version_number end
end
local function before(version_number)
	--: is(version_number, Number)
	--: returns(Function({ DataLayoutContext }, { Boolean }))
	return function(context) return context.layout_version_number < version_number end
end
local function since_except_long_term_support(first_version_number)
	--: is(first_version_number, Number)
	--: returns(Function({ DataLayoutContext }, { Boolean }))
	return function(context) return context.layout_version_number >= first_version_number and not context.is_long_term_support end
end
local function since_code_format(first_code_format_version)
	--: is(first_code_format_version, Number)
	--: returns(Function({ DataLayoutContext }, { Boolean }))
	return function(context) return context.code_format_version >= first_code_format_version end
end
local is_game_maker_2 = since(version(2))

local function get_number(context, field_name)
	--: is(context, DataLayoutContext); is(field_name, String)
	--: returns(Number)
	local value = context.read_fields[field_name]
	return type(value) == "number" and value or 0
end
local function count_of(field_name)
	--: is(field_name, String)
	--: returns(Function({ DataLayoutContext }, { Number }))
	return function(context) return get_number(context, field_name) end
end
local function times(repetition_count)
	--: is(repetition_count, Number)
	--: returns(Function({ DataLayoutContext }, { Number }))
	return function() return repetition_count end
end
local function fields_with_number(prefixes, field_layout)
	--: is(prefixes, List(String)); is(field_layout, DataLayout)
	--: returns(List(DataLayoutField))
	local fields = {} --: is(fields, List(DataLayoutField))
	for index, name in ipairs(prefixes) do fields[index] = field(name, field_layout) end
	return fields
end
local function join_fields(field_lists)
	--: is(field_lists, List(List(DataLayoutField)))
	--: returns(List(DataLayoutField))
	local joined_fields = {} --: is(joined_fields, List(DataLayoutField))
	for _, fields in ipairs(field_lists) do
		for _, one_field in ipairs(fields) do joined_fields[#joined_fields + 1] = one_field end
	end
	return joined_fields
end
-- Some chunks begin with the version of their own format.
local function with_format_version(layout)
	--: is(layout, DataLayout)
	--: returns(DataLayout)
	return record({
		field("chunk_format_version", special(function(_, cursor)
			cursor.align_read_position()
			if cursor.read_data_number("u32") ~= 1 then cursor.fail_as_other_layout() end
			return 1
		end)),
		field("items", layout),
	})
end

-- General information -----------------------------------------------------------------------------

M.game_information_layout = record({
	field("is_debugger_disabled", u8), field("code_format_version", u8), field("padding", u16), field("file_name", text), field("configuration", text), field("last_object_id", u32), field("last_tile_id", u32), field("game_id", u32),
	field("direct_play_guid", byte_range(times(16))), field("name", text), field("version_major", u32), field("version_minor", u32), field("version_release", u32), field("version_build", u32),
	field("window_width", u32), field("window_height", u32), field("flags", u32), field("license_crc32", u32), field("license_md5", byte_range(times(16))), field("created_at_unix_seconds", u64), field("display_name", text),
	field("active_targets", u64), field("function_classifications", u64), field("steam_app_id", i32), field("debugger_port", u32, since_code_format(14)), field("room_order", list(i32)),
	field("checked_random_numbers", byte_range(times(40)), is_game_maker_2), field("frames_per_second", f32, is_game_maker_2), field("allows_statistics", boolean, is_game_maker_2), field("game_guid", byte_range(times(16)), is_game_maker_2),
}) --: is(M.game_information_layout, DataLayout)

local constants = list(record({ field("name", text), field("value", text) }))
local flags_options = record({
	field("format_marker", i32), field("shader_extension_version", i32), field("flags", u64), field("scale", i32), field("window_color", u32), field("color_depth", u32), field("resolution", u32), field("frequency", u32), field("vertex_sync", u32), field("priority", u32),
	field("background_image_address", u32), field("foreground_image_address", u32), field("loading_image_address", u32), field("loading_image_alpha", u32), field("constants", constants),
})
local boolean_options = record(join_fields({
	fields_with_number({ "full_screen", "interpolate_pixels", "use_new_audio", "no_border", "show_cursor" }, boolean), { field("scale", i32) }, fields_with_number({ "sizeable", "stay_on_top" }, boolean), { field("window_color", u32), field("change_resolution", boolean) },
	fields_with_number({ "color_depth", "resolution", "frequency" }, u32), { field("no_buttons", boolean), field("vertex_sync", u32) }, fields_with_number({ "screen_key", "help_key", "quit_key", "save_key", "screenshot_key", "close_button" }, boolean),
	{ field("priority", u32) }, fields_with_number({ "freeze", "show_progress" }, boolean), fields_with_number({ "background_image_address", "foreground_image_address", "loading_image_address" }, u32),
	{ field("loading_image_is_transparent", boolean), field("loading_image_alpha", u32) }, fields_with_number({ "scale_progress", "display_errors", "write_errors", "abort_on_errors", "treat_uninitialized_as_zero", "creation_event_order" }, boolean), { field("constants", constants) },
}))
local options = choice(function(_, cursor) return cursor.peek_data_number("i32") == -2 ^ 31 and flags_options or boolean_options end)

-- Curves and sequences --------------------------------------------------------------

local curve_points = list(record({
	field("x", f32), field("value", f32), field("bezier_x0", f32, since(version(2, 3, 1))), field("bezier_y0", f32, since(version(2, 3, 1))), field("bezier_x1", f32, since(version(2, 3, 1))), field("bezier_y1", f32, since(version(2, 3, 1))),
	field("padding", u32, before(version(2, 3, 1))),
}))
local curve_fields = { field("graph_type", u32), field("channels", list(record({ field("name", text), field("curve_type", u32), field("iterations", u32), field("points", curve_points) }))) } --: is(curve_fields, List(DataLayoutField))
local named_curve = record(join_fields({ { field("name", text) }, curve_fields }))

local function keyframes(value_layout)
	--: is(value_layout, DataLayout)
	--: returns(DataLayout)
	return list(record({ field("key", f32), field("length", f32), field("is_stretched", boolean), field("is_disabled", boolean), field("channels", list(record({ field("channel", i32), field("value", value_layout) }))) }))
end
local function interpolated_keyframes(value_layout)
	--: is(value_layout, DataLayout)
	--: returns(DataLayout)
	return record({ field("interpolation", i32), field("keyframes", keyframes(record({
		field("value", value_layout), field("has_own_curve", boolean), field("curve_id", i32),
		field("own_curve", record(curve_fields), function(context) return context.read_fields.has_own_curve == true end),
	}))) })
end
local keyframes_by_track_type = {
	GMAudioTrack = keyframes(record({ field("sound_id", i32), field("always_zero", u32), field("playback_mode", i32) })),
	GMInstanceTrack = keyframes(i32), GMGraphicTrack = keyframes(i32), GMSequenceTrack = keyframes(i32), GMSpriteFramesTrack = keyframes(i32), GMBoolTrack = keyframes(i32), GMParticleTrack = keyframes(i32), GMStringTrack = keyframes(text),
	GMColourTrack = interpolated_keyframes(i32), GMRealTrack = interpolated_keyframes(f32), GMAudioEffectTrack = interpolated_keyframes(f32),
	GMTextTrack = keyframes(record({ field("text", text), field("is_wrapped", boolean), field("alignment", i32), field("font_id", i32), field("wrap_mode", i32, since(version(2024, 14))), field("origin", i32, since(version(2024, 14))) })),
} --: is(keyframes_by_track_type, Map(String, DataLayout))
local track = choice(function() return nil end)
-- A track can contain tracks.
track = record({
	field("track_type", text), field("name", text), field("builtin_name", i32), field("traits", i32), field("is_creation_track", boolean), field("tag_count", i32), field("owned_curve_count", i32), field("track_count", i32),
	field("tags", repeated(i32, count_of("tag_count"))), field("owned_curves", repeated(record({ field("resource_type", text), field("curve", named_curve) }), count_of("owned_curve_count"))),
	field("tracks", repeated(choice(function() return track end), count_of("track_count"))),
	field("keyframes", choice(function(context)
		local track_type = context.read_fields.track_type
		-- Groups and masks have none.
		return type(track_type) == "string" and keyframes_by_track_type[track_type] or record({})
	end)),
})
local sequence = record({
	field("name", text), field("playback", u32), field("playback_speed", f32), field("playback_speed_type", u32), field("length", f32), field("origin_x", i32), field("origin_y", i32), field("volume", f32), field("width", f32, since(version(2024, 13))), field("height", f32, since(version(2024, 13))),
	field("broadcast_messages", keyframes(list(text))), field("tracks", list(track)), field("functions", list(record({ field("id", i32), field("name", text) }))), field("moments", keyframes(list(text))),
})

-- Sprites ------------------------------------------------------------------------------------------

local function calculate_mask_byte_count(context)
	--: is(context, DataLayoutContext)
	--: returns(Number)
	local width, height = get_number(context, "width"), get_number(context, "height")
	if context.layout_version_number >= version(2024, 6) then
		width, height = get_number(context, "margin_right") - get_number(context, "margin_left") + 1, get_number(context, "margin_bottom") - get_number(context, "margin_top") + 1
	end
	return math.floor((width + 7) / 8) * height * get_number(context, "collision_mask_count")
end
local function is_field_set(field_name)
	--: is(field_name, String)
	--: returns(Function({ DataLayoutContext }, { Boolean }))
	return function(context) return get_number(context, field_name) ~= 0 end
end
local function is_special_sprite(context)
	--: is(context, DataLayoutContext)
	--: returns(Boolean)
	return get_number(context, "special_sprite_marker") == -1
end
local function is_sprite_with_images(context)
	--: is(context, DataLayoutContext)
	--: returns(Boolean)
	return not is_special_sprite(context) or get_number(context, "sprite_type") == 0
end
local UNREAD_SPRITE_TYPES = { "a Flash animation", "a Spine animation", "a vector drawing" } --: is(UNREAD_SPRITE_TYPES, List(String))
local sprite = record({
	field("name", text), field("width", u32), field("height", u32), field("margin_left", i32), field("margin_right", i32), field("margin_bottom", i32), field("margin_top", i32), field("is_transparent", boolean), field("is_smooth", boolean), field("is_preloaded", boolean),
	field("bounding_box_mode", u32), field("collision_mask_type", u32), field("origin_x", i32), field("origin_y", i32),
	-- -1, or the number of images in a sprite without what follows here.
	field("special_sprite_marker", i32), field("sprite_format_version", u32, is_special_sprite), field("sprite_type", u32, is_special_sprite),
	field("playback_speed", f32, function(context) return is_special_sprite(context) and is_game_maker_2(context) end), field("playback_speed_type", u32, function(context) return is_special_sprite(context) and is_game_maker_2(context) end),
	field("sequence", pointer(record({ field("sequence_format_version", u32), field("sequence", sequence) })), function(context) return get_number(context, "sprite_format_version") >= 2 and is_game_maker_2(context) end),
	field("nine_slice", pointer(record({ field("left", i32), field("top", i32), field("right", i32), field("bottom", i32), field("is_enabled", boolean), field("tile_modes", repeated(i32, times(5))) })), function(context) return get_number(context, "sprite_format_version") >= 3 and is_game_maker_2(context) end),
	field("other_sprite_content", choice(function(context)
		local description = UNREAD_SPRITE_TYPES[get_number(context, "sprite_type")]
		return description and unread(description) or nil
	end), function(context) return not is_sprite_with_images(context) end),
	field("image_count", u32, is_special_sprite), field("image_addresses", repeated(u32, function(context) return get_number(context, is_special_sprite(context) and "image_count" or "special_sprite_marker") end), is_sprite_with_images),
	field("collision_mask_count", u32, is_sprite_with_images), field("collision_masks", byte_range(calculate_mask_byte_count), is_sprite_with_images),
})

-- Objects and rooms -------------------------------------------------------------------------------

local action = record({
	field("library_id", u32), field("id", u32), field("kind", u32), field("uses_relative", boolean), field("is_question", boolean), field("uses_apply_to", boolean), field("execution_type", u32), field("name", text), field("code_id", i32),
	field("argument_count", u32), field("who", i32), field("is_relative", boolean), field("is_not", boolean), field("always_zero", u32),
})
local object = record({
	field("name", text), field("sprite_id", i32), field("is_visible", boolean), field("is_managed", boolean, function(context) return context.layout_version_number >= version(2022, 5) and context.layout_version_number < version(2026, 1) end), field("is_solid", boolean),
	field("depth", i32), field("is_persistent", boolean), field("parent_object_id", i32), field("mask_sprite_id", i32), field("uses_physics", boolean), field("is_sensor", boolean), field("collision_shape", u32), field("density", f32), field("restitution", f32),
	field("collision_group", u32), field("linear_damping", f32), field("angular_damping", f32), field("physics_vertex_count", i32), field("friction", f32), field("is_awake", boolean), field("is_kinematic", boolean),
	field("physics_vertices", repeated(record({ field("x", f32), field("y", f32) }), count_of("physics_vertex_count"))),
	-- By type of event.
	field("events", pointer_list(pointer_list(record({ field("event_subtype", u32), field("actions", pointer_list(action)) })))),
})

local effect_property = record({ field("kind", i32), field("name", text), field("value", text) })
local effect_properties = list(effect_property)
local instance_fields = {
	field("x", i32), field("y", i32), field("object_id", i32), field("instance_id", u32), field("creation_code_id", i32), field("scale_x", f32), field("scale_y", f32), field("image_speed", f32, since(version(2, 2, 2, 302))), field("image_index", i32, since(version(2, 2, 2, 302))),
	field("color", u32), field("rotation", f32), field("precreation_code_id", i32, since_code_format(16)),
} --: is(instance_fields, List(DataLayoutField))
local tile = record({
	field("x", i32), field("y", i32), field("background_or_sprite_id", i32), field("source_x", i32), field("source_y", i32), field("width", u32), field("height", u32), field("depth", i32), field("instance_id", u32), field("scale_x", f32), field("scale_y", f32), field("color", u32),
})
local function animated_instance_fields(resource_field_name)
	--: is(resource_field_name, String)
	--: returns(List(DataLayoutField))
	return {
		field("name", text), field(resource_field_name, i32), field("x", i32), field("y", i32), field("scale_x", f32), field("scale_y", f32), field("color", u32), field("animation_speed", f32), field("animation_speed_type", u32), field("frame_index", f32), field("rotation", f32),
	}
end
local sprite_instance_fields, sequence_instance_fields = animated_instance_fields("sprite_id"), animated_instance_fields("sequence_id")
local text_instance_fields = {
	field("name", text), field("x", i32), field("y", i32), field("font_id", i32), field("scale_x", f32), field("scale_y", f32), field("rotation", f32), field("color", u32), field("origin_x", f32), field("origin_y", f32), field("text", text), field("alignment", i32),
	field("character_spacing", f32), field("line_spacing", f32), field("paragraph_spacing", f32, since(version(2024, 14))), field("frame_width", f32), field("frame_height", f32), field("is_wrapped", boolean), field("wrap_mode", i32, since(version(2024, 14))), field("origin", i32, since(version(2024, 14))),
} --: is(text_instance_fields, List(DataLayoutField))
local particle_system_instance = record({
	field("name", text), field("instance_id", i32, since(version(2024, 14))), field("particle_system_id", i32), field("x", i32), field("y", i32), field("scale_x", f32), field("scale_y", f32), field("color", u32), field("rotation", f32),
})

-- Since 2024.2, the tiles of a layer are runs: below 128, so many different tiles follow, and otherwise one that is repeated so many times, and once more.
local function read_compressed_tiles(context, cursor)
	--: is(context, DataLayoutContext); is(cursor, DataChunkCursor)
	--: returns(json.Json)
	local start_byte, width, height = cursor.get_read_position(), get_number(context, "width_in_tiles"), get_number(context, "height_in_tiles")
	local tile_count, read_tile_count, last_tile, tile_before_last = width * height, 0, nil, nil --: is(last_tile, Optional(Number)); is(tile_before_last, Optional(Number))
	while read_tile_count < tile_count do
		local run_byte = cursor.read_data_number("u8")
		if run_byte >= 128 then
			local run_length = run_byte - 127
			tile_before_last = last_tile
			last_tile = cursor.read_data_number("u32")
			if run_length > 1 then tile_before_last = last_tile end
			read_tile_count = read_tile_count + run_length
		else
			for _ = 1, math.min(run_byte, tile_count - read_tile_count) do tile_before_last, last_tile = last_tile, cursor.read_data_number("u32") end
			read_tile_count = read_tile_count + run_byte
		end
	end
	-- If the last two tiles differ, or there is only one, another run follows that no tile belongs to.
	if tile_count > 0 and (tile_count == 1 or last_tile ~= tile_before_last) and (cursor.read_data_number("u8") ~= 0x81 or cursor.read_data_number("u32") ~= 0xFFFFFFFF) then cursor.fail_as_other_layout() end
	return { discriminator = "object", fields = { range_start_byte = start_byte, range_byte_count = cursor.get_read_position() - start_byte } }
end

local layer_content_by_type = {
	[1] = record({
		field("is_visible", boolean), field("is_foreground", boolean), field("sprite_id", i32), field("is_tiled_horizontally", boolean), field("is_tiled_vertically", boolean), field("is_stretched", boolean), field("color", u32), field("first_frame", f32), field("animation_speed", f32), field("animation_speed_type", u32),
	}),
	[2] = record({ field("instance_ids", list(u32)) }),
	[3] = record({
		field("legacy_tiles", pointer(pointer_list(tile))), field("sprites", pointer(pointer_list(record(sprite_instance_fields)))), field("sequences", pointer(pointer_list(record(sequence_instance_fields))), since(version(2, 3))),
		field("nine_slices", pointer(pointer_list(record(sprite_instance_fields))), function(context) return context.layout_version_number >= version(2, 3) and context.layout_version_number < version(2, 3, 2) end),
		field("particle_systems", pointer(pointer_list(particle_system_instance)), since_except_long_term_support(version(2023, 2))), field("texts", pointer(pointer_list(record(text_instance_fields))), since(version(2024, 6))),
	}),
	[4] = record({
		field("tileset_id", i32), field("width_in_tiles", u32), field("height_in_tiles", u32), field("tiles", byte_range(function(context) return get_number(context, "width_in_tiles") * get_number(context, "height_in_tiles") * 4 end), before(version(2024, 2))),
		field("compressed_tiles", special(read_compressed_tiles), since(version(2024, 2))),
	}),
	[6] = choice(function(context) return context.layout_version_number < version(2022, 1) and record({ field("effect_type", text), field("effect_properties", effect_properties) }) or record({}) end),
} --: is(layer_content_by_type, Map(Number, DataLayout))
-- Path layers have nothing else.
layer_content_by_type[0], layer_content_by_type[7] = record({}), record({})
local layer = record({
	field("name", text), field("id", u32), field("layer_type", u32), field("depth", i32), field("offset_x", f32), field("offset_y", f32), field("speed_x", f32), field("speed_y", f32), field("is_visible", boolean),
	field("is_effect_enabled", boolean, since(version(2022, 1))), field("effect_type", text, since(version(2022, 1))), field("effect_properties", effect_properties, since(version(2022, 1))),
	field("content", choice(function(context) return layer_content_by_type[get_number(context, "layer_type")] end)),
})
local room = record({
	field("name", text), field("caption", text), field("width", u32), field("height", u32), field("speed", u32), field("is_persistent", boolean), field("background_color", u32), field("draws_background_color", boolean), field("creation_code_id", i32), field("flags", u32),
	field("backgrounds", pointer(pointer_list(record({
		field("is_enabled", boolean), field("is_foreground", boolean), field("background_id", i32), field("x", i32), field("y", i32), field("is_tiled_horizontally", i32), field("is_tiled_vertically", i32), field("speed_x", i32), field("speed_y", i32), field("is_stretched", boolean),
	})))),
	field("views", pointer(pointer_list(record({
		field("is_enabled", boolean), field("view_x", i32), field("view_y", i32), field("view_width", i32), field("view_height", i32), field("port_x", i32), field("port_y", i32), field("port_width", i32), field("port_height", i32), field("border_x", u32), field("border_y", u32),
		field("speed_x", i32), field("speed_y", i32), field("object_id", i32),
	})))),
	field("instances", pointer(pointer_list(record(instance_fields)))), field("tiles", pointer(pointer_list(tile))), field("instance_creation_order", pointer(list(u32)), since(version(2024, 13))), field("has_physics_world", boolean), field("physics_top", u32), field("physics_left", u32), field("physics_right", u32),
	field("physics_bottom", u32), field("gravity_x", f32), field("gravity_y", f32), field("meters_per_pixel", f32), field("layers", pointer(pointer_list(layer)), is_game_maker_2), field("sequences", pointer(list(i32)), since(version(2, 3))),
})

-- User interface layers (2024.13) -----------------------------------------------------------------

local flexible_length = record({ field("value", f32), field("unit", i32) })
local container_fields = join_fields({
	fields_with_number({ "align_items", "direction", "wrap", "align_content" }, i32), fields_with_number({ "row_gap", "column_gap" }, f32), fields_with_number({ "padding_left", "padding_right", "padding_top", "padding_bottom" }, flexible_length), fields_with_number({ "justify_content", "layout_direction" }, i32),
})
local placement_fields = { field("is_visible", boolean), field("anchor", i32), field("stretches_width", boolean), field("stretches_height", boolean), field("is_tiled_horizontally", boolean), field("is_tiled_vertically", boolean), field("keeps_aspect_ratio", boolean) } --: is(placement_fields, List(DataLayoutField))
local node_content_by_type = {
	[0] = record(join_fields({ { field("name", text), field("draw_space", i32), field("is_visible", boolean) }, container_fields })),
	[1] = record(join_fields({
		{ field("name", text) }, fields_with_number({ "width", "height", "minimum_width", "minimum_height", "maximum_width", "maximum_height", "offset_left", "offset_right", "offset_top", "offset_bottom" }, flexible_length),
		{ field("clips_contents", boolean), field("position_type", i32), field("align_self", i32) }, fields_with_number({ "margin_left", "margin_right", "margin_top", "margin_bottom" }, flexible_length), { field("grow", f32), field("shrink", f32) }, container_fields,
	})),
	[3] = record(join_fields({ instance_fields, placement_fields })), [4] = record(join_fields({ sequence_instance_fields, placement_fields })), [5] = record(join_fields({ sprite_instance_fields, placement_fields })), [6] = record(join_fields({ text_instance_fields, placement_fields })),
	[7] = record({ field("is_enabled", boolean), field("effect_type", text), field("effect_properties", pointer_list(effect_property)) }),
} --: is(node_content_by_type, Map(Number, DataLayout))
local node = choice(function() return nil end)
node = record({
	field("node_type", i32),
	field("content", choice(function(context)
		local content_layout = node_content_by_type[get_number(context, "node_type")]
		return content_layout and pointer(content_layout) or nil
	end)),
	field("children", pointer_list(choice(function() return node end))),
})

-- Shaders and textures ----------------------------------------------------------------------------

local SHADER_PROGRAM_NAMES = { "hlsl11_vertex", "hlsl11_pixel", "pssl_vertex", "pssl_pixel", "cg_vita_vertex", "cg_vita_pixel", "cg_ps3_vertex", "cg_ps3_pixel" } --: is(SHADER_PROGRAM_NAMES, List(String))
-- The addresses of the compiled programs are in the record, and they end where the next one begins.
local function read_shader_programs(context, cursor)
	--: is(context, DataLayoutContext); is(cursor, DataChunkCursor)
	--: returns(json.Json)
	local program_fields, starts = {}, {} --: is(program_fields, Map(String, json.Json)); is(starts, List(Number))
	for _, program_name in ipairs(SHADER_PROGRAM_NAMES) do
		local start_byte = get_number(context, program_name .. "_address")
		if start_byte ~= 0 then starts[#starts + 1] = start_byte end
	end
	starts[#starts + 1] = cursor.get_item_end()
	local index = 1
	for _, program_name in ipairs(SHADER_PROGRAM_NAMES) do
		local start_byte = get_number(context, program_name .. "_address")
		if start_byte ~= 0 then
			index = index + 1
			local byte_count = (starts[index] or start_byte) - start_byte
			if byte_count < 0 then cursor.fail_as_other_layout() end
			cursor.claim_shared_bytes(start_byte, math.max(0, byte_count))
			program_fields[program_name] = { discriminator = "object", fields = { range_start_byte = start_byte, range_byte_count = byte_count } }
		end
	end
	return { discriminator = "object", fields = program_fields }
end
local function is_shader_for_ps3(context)
	--: is(context, DataLayoutContext)
	--: returns(Boolean)
	return context.code_format_version > 13 and get_number(context, "shader_format_version") >= 2
end
local shader = record({
	field("name", text), field("shader_type", u32), field("glsl_es_vertex", text), field("glsl_es_fragment", text), field("glsl_vertex", text), field("glsl_fragment", text), field("hlsl9_vertex", text), field("hlsl9_fragment", text), field("hlsl11_vertex_address", u32), field("hlsl11_pixel_address", u32),
	field("vertex_attributes", list(text)), field("shader_format_version", i32, since_code_format(14)), field("pssl_vertex_address", u32, since_code_format(14)), field("pssl_vertex_byte_count", u32, since_code_format(14)), field("pssl_pixel_address", u32, since_code_format(14)),
	field("pssl_pixel_byte_count", u32, since_code_format(14)), field("cg_vita_vertex_address", u32, since_code_format(14)), field("cg_vita_vertex_byte_count", u32, since_code_format(14)), field("cg_vita_pixel_address", u32, since_code_format(14)), field("cg_vita_pixel_byte_count", u32, since_code_format(14)),
	field("cg_ps3_vertex_address", u32, is_shader_for_ps3), field("cg_ps3_vertex_byte_count", u32, is_shader_for_ps3), field("cg_ps3_pixel_address", u32, is_shader_for_ps3), field("cg_ps3_pixel_byte_count", u32, is_shader_for_ps3), field("compiled_programs", special(read_shader_programs)),
})

local font = record({
	-- Since 2.3, the size is the negative of a floating-point number.
	field("name", text), field("display_name", text), field("size", u32), field("is_bold", boolean), field("is_italic", boolean), field("first_character", u16), field("character_set", u8), field("antialiasing", u8), field("last_character", u32), field("texture_item_address", u32),
	field("scale_x", f32), field("scale_y", f32), field("ascender_offset", i32, since_code_format(17)), field("ascender", u32, since(version(2022, 2))), field("signed_distance_field_spread", u32, since_except_long_term_support(version(2023, 2))), field("line_height", u32, since(version(2023, 6))),
	field("glyphs", pointer_list(record({
		field("character", u16), field("source_x", u16), field("source_y", u16), field("source_width", u16), field("source_height", u16), field("shift", i16), field("offset", i16), field("always_zero", i16, since(version(2024, 11))),
		field("kernings", { discriminator = "list", has_16_bit_count = true, list_item_layout = record({ field("character", i16), field("shift_change", i16) }) }),
	}))),
})
local tileset = record({
	field("name", text), field("is_transparent", boolean), field("is_smooth", boolean), field("is_preloaded", boolean), field("texture_item_address", u32), field("tileset_format_version", u32, is_game_maker_2), field("tile_width", u32, is_game_maker_2), field("tile_height", u32, is_game_maker_2),
	field("tile_separation_x", u32, since(version(2024, 14, 1))), field("tile_separation_y", u32, since(version(2024, 14, 1))), field("output_border_x", u32, is_game_maker_2), field("output_border_y", u32, is_game_maker_2), field("column_count", u32, is_game_maker_2), field("frame_count", u32, is_game_maker_2),
	field("tile_count", u32, is_game_maker_2), field("exported_sprite_id", i32, is_game_maker_2), field("frame_duration_microseconds", i64, is_game_maker_2),
	field("tile_ids", repeated(u32, function(context) return get_number(context, "tile_count") * get_number(context, "frame_count") end), is_game_maker_2),
})

-- Code ----------------------------------------------------------------------------------------------

local function is_code_apart(context)
	--: is(context, DataLayoutContext)
	--: returns(Boolean)
	return context.code_format_version >= 15
end
local function is_code_inside(context)
	--: is(context, DataLayoutContext)
	--: returns(Boolean)
	return context.code_format_version < 15
end
local code = record({
	field("name", text), field("code_byte_count", u32), field("instructions", byte_range(count_of("code_byte_count")), is_code_inside), field("local_variable_count", u16, is_code_apart), field("argument_count_and_flag", u16, is_code_apart),
	-- Functions in a script have the same instructions as the script, and begin somewhere in them.
	field("instructions", special(function(context, cursor)
		local position, byte_count = cursor.get_read_position(), get_number(context, "code_byte_count")
		local start_byte = position + cursor.read_data_number("i32")
		if byte_count > 0 then cursor.claim_shared_bytes(start_byte, byte_count) end
		return { discriminator = "object", fields = { range_start_byte = start_byte, range_byte_count = byte_count } }
	end), is_code_apart),
	field("first_instruction_offset", u32, is_code_apart),
})
-- Returns how many items of this size still fit into the chunk.
local function until_end(item_byte_count)
	--: is(item_byte_count, Number)
	--: returns(Function({ DataLayoutContext, DataChunkCursor }, { Number }))
	return function(_, cursor) return math.floor((cursor.get_item_end() - cursor.get_read_position()) / item_byte_count) end
end
-- first_occurrence_address: Of an instruction. Each says where the next one is that uses the same variable or function. -1 if there is none.
local variables = choice(function(context)
	if not is_code_apart(context) then return record({ field("variables", repeated(record({ field("name", text), field("occurrence_count", u32), field("first_occurrence_address", i32) }), until_end(12))) }) end
	return record({
		field("instance_variable_count", u32), field("largest_instance_variable_count", u32), field("largest_local_variable_count", u32),
		field("variables", repeated(record({ field("name", text), field("scope", i32), field("id", i32), field("occurrence_count", u32), field("first_occurrence_address", i32) }), until_end(20))),
	})
end)
local function_record = record({ field("name", text), field("occurrence_count", u32), field("first_occurrence_address", i32) })
local functions = choice(function(context)
	if not is_code_apart(context) then return record({ field("functions", repeated(function_record, until_end(12))) }) end
	return record({
		field("functions", list(function_record)),
		field("local_variables_of_code", list(record({ field("local_variable_count", u32), field("code_name", text), field("local_variables", repeated(record({ field("index", u32), field("name", text) }), count_of("local_variable_count"))) })), before(version(2024, 8))),
	})
end)

-- Extensions and particles ------------------------------------------------------------------------

local extension_files = pointer_list(record({
	field("file_name", text), field("cleanup_script", text), field("initialization_script", text), field("kind", u32),
	field("functions", pointer_list(record({ field("name", text), field("id", u32), field("kind", u32), field("result_type", u32), field("external_name", text), field("argument_types", list(u32)) }))),
}))
local extension = record({
	field("folder_name", text), field("name", text), field("version", text, since(version(2023, 4))), field("class_name", text), field("files", extension_files, before(version(2022, 6))), field("files", pointer(extension_files), since(version(2022, 6))),
	field("options", pointer(pointer_list(record({ field("name", text), field("value", text), field("kind", u32) }))), since(version(2022, 6))),
})
local function has_product_ids(context)
	--: is(context, DataLayoutContext)
	--: returns(Boolean)
	return is_game_maker_2(context) or context.engine_build_number >= 1773 or context.engine_build_number == 1559
end
local extensions = record({ field("items", pointer_list(extension)), field("product_ids", byte_range(function(context)
	local items = context.read_fields.items
	return 16 * (type(items) == "table" and items.discriminator == "list" and #items.items or 0)
end), has_product_ids) })

local since_2023_4, since_2023_6, since_2023_8, before_2023_8 = since(version(2023, 4)), since(version(2023, 6)), since(version(2023, 8)), before(version(2023, 8))
local function with_presence(fields, find_is_present)
	--: is(fields, List(DataLayoutField)); is(find_is_present, Function({ DataLayoutContext }, { Boolean }))
	--: returns(List(DataLayoutField))
	local present_fields = {} --: is(present_fields, List(DataLayoutField))
	for index, one_field in ipairs(fields) do present_fields[index] = field(one_field.layout_field_name, one_field.field_layout, find_is_present) end
	return present_fields
end
local particle_emitter = record(join_fields({
	{ field("name", text), field("is_enabled", boolean, since_2023_6), field("emit_mode", i32), field("particle_count", i32, before_2023_8) },
	with_presence({ field("particle_count", f32), field("is_particle_count_relative", boolean), field("delay_minimum", f32), field("delay_maximum", f32), field("delay_unit", i32), field("interval_minimum", f32), field("interval_maximum", f32), field("interval_unit", i32) }, since_2023_8),
	{ field("distribution", i32), field("shape", i32) }, fields_with_number({ "region_x", "region_y", "region_width", "region_height", "rotation" }, f32), { field("sprite_id", i32), field("texture", i32), field("frame_index", f32) },
	with_presence(fields_with_number({ "is_animated", "is_stretched", "has_random_frame" }, boolean), since_2023_4), fields_with_number({ "start_color", "middle_color", "end_color" }, u32), { field("has_additive_blending", boolean) }, fields_with_number({ "lifetime_minimum", "lifetime_maximum", "scale_x", "scale_y" }, f32),
	with_presence(fields_with_number({ "size_minimum_x", "size_maximum_x", "size_minimum_y", "size_maximum_y", "size_increase_x", "size_increase_y", "size_wiggle_x", "size_wiggle_y" }, f32), since_2023_8),
	with_presence(fields_with_number({ "size_minimum", "size_maximum", "size_increase", "size_wiggle" }, f32), before_2023_8),
	fields_with_number({ "speed_minimum", "speed_maximum", "speed_increase", "speed_wiggle", "gravity_force", "gravity_direction", "direction_minimum", "direction_maximum", "direction_increase", "direction_wiggle", "orientation_minimum", "orientation_maximum", "orientation_increase", "orientation_wiggle" }, f32),
	{ field("is_orientation_relative", boolean), field("emitter_id_on_death", i32), field("particle_count_on_death", i32), field("emitter_id_on_update", i32), field("particle_count_on_update", i32) },
}))

-- All chunks --------------------------------------------------------------------------------------

local function chunk(chunk_root_layout, layout_version_candidates)
	--: is(chunk_root_layout, DataLayout); is(layout_version_candidates, Optional(List(Number)))
	--: returns(ChunkLayout)
	return { chunk_root_layout = chunk_root_layout, layout_version_candidates = layout_version_candidates or {} }
end
local texture_group_resources = pointer(list(i32))
-- STRG, with all strings, isn't here, nor is GEN8, which has the game information.
M.layout_by_chunk_name = {
	OPTN = chunk(options),
	DAFL = chunk(record({})),
	LANG = chunk(record({
		field("unknown_number", u32), field("language_count", u32), field("entry_count", u32), field("entry_ids", repeated(text, count_of("entry_count"))), field("language_texts", choice(function(context)
			local entry_count = get_number(context, "entry_count")
			return repeated(record({ field("name", text), field("region", text), field("entries", repeated(text, times(entry_count))) }), times(get_number(context, "language_count")))
		end)),
	})),
	EXTN = chunk(extensions, { version(2022, 6), version(2023, 4) }),
	SOND = chunk(pointer_list(record({
		field("name", text), field("flags", u32), field("file_type", text), field("file_name", text), field("effects", u32), field("volume", f32), field("pitch", f32), field("audio_group_id_or_preload_flag", i32), field("audio_id", i32), field("length_in_seconds", f32, since(version(2024, 6))),
	})), { version(2024, 6) }),
	AGRP = chunk(pointer_list(record({ field("name", text), field("path", text, since(version(2024, 14))) })), { version(2024, 14) }),
	SPRT = chunk(pointer_list(sprite), { version(2, 3, 1), version(2024, 6), version(2024, 13), version(2024, 14) }),
	BGND = chunk(pointer_list(tileset), { version(2024, 14, 1) }),
	PATH = chunk(pointer_list(record({ field("name", text), field("is_smooth", boolean), field("is_closed", boolean), field("precision", u32), field("points", list(record({ field("x", f32), field("y", f32), field("speed", f32) }))) }))),
	SCPT = chunk(pointer_list(record({ field("name", text), field("code_id_and_constructor_flag", u32) }))),
	GLOB = chunk(list(i32)), GMEN = chunk(list(i32)),
	SHDR = chunk(pointer_list(shader)),
	FONT = chunk(record({ field("items", pointer_list(font)), field("padding", byte_range(times(512)), before(version(2024, 14))) }), { version(2022, 2), version(2023, 2), version(2023, 6), version(2024, 11), version(2024, 14) }),
	TMLN = chunk(pointer_list(record({ field("name", text), field("moment_count", u32), field("moments", repeated(record({ field("step", u32), field("actions", pointer(pointer_list(action))) }), count_of("moment_count"))) }))),
	OBJT = chunk(pointer_list(object), { version(2022, 5), version(2026, 1) }),
	ROOM = chunk(pointer_list(room), { version(2, 2, 2, 302), version(2, 3), version(2, 3, 2), version(2022, 1), version(2023, 2), version(2024, 2), version(2024, 6), version(2024, 13), version(2024, 14) }),
	UILR = chunk(pointer_list(node), { version(2024, 14) }),
	TPAG = chunk(pointer_list(record(join_fields({ fields_with_number({ "source_x", "source_y", "source_width", "source_height", "target_x", "target_y", "target_width", "target_height", "bounding_width", "bounding_height" }, u16), { field("texture_page_id", i16) } })))),
	EMBI = chunk(with_format_version(list(record({ field("name", text), field("texture_item_address", u32) })))),
	TGIN = chunk(with_format_version(pointer_list(record({
		field("name", text), field("folder", text, since(version(2022, 9))), field("file_extension", text, since(version(2022, 9))), field("load_type", i32, since(version(2022, 9))), field("texture_page_ids", texture_group_resources), field("sprite_ids", texture_group_resources),
		field("spine_sprite_ids", texture_group_resources, function(context) return context.layout_version_number < version(2023, 1) or context.is_long_term_support end), field("font_ids", texture_group_resources), field("tileset_ids", texture_group_resources),
	}))), { version(2022, 9), version(2023, 1) }),
	CODE = chunk(pointer_list(code)), VARI = chunk(variables), FUNC = chunk(functions, { version(2024, 8) }),
	TXTR = chunk(pointer_list(record({
		field("scaled", u32), field("generated_mipmap_count", u32, since(version(2, 0, 6))), field("image_byte_count", u32, since(version(2022, 3))), field("width", i32, since(version(2022, 9))), field("height", i32, since(version(2022, 9))), field("index_in_texture_group", i32, since(version(2022, 9))),
		field("image_start_byte", following_data),
	})), { version(2, 0, 6), version(2022, 3), version(2022, 9) }),
	AUDO = chunk(pointer_list(record({ field("audio_byte_count", u32), field("audio", byte_range(count_of("audio_byte_count"))) }))),
	ACRV = chunk(with_format_version(pointer_list(named_curve)), { version(2, 3, 1) }),
	SEQN = chunk(with_format_version(pointer_list(sequence)), { version(2, 3, 1), version(2024, 13), version(2024, 14) }),
	TAGS = chunk(with_format_version(record({ field("tags", list(text)), field("tags_by_resource", pointer_list(record({ field("resource_id", i32), field("tags", list(text)) }))) }))),
	FEAT = chunk(list(text)),
	FEDS = chunk(with_format_version(pointer_list(record({ field("name", text), field("value", text) })))),
	PSEM = chunk(with_format_version(pointer_list(particle_emitter)), { version(2023, 4), version(2023, 6), version(2023, 8) }),
	PSYS = chunk(with_format_version(pointer_list(record({ field("name", text), field("origin_x", i32), field("origin_y", i32), field("draw_order", i32), field("uses_global_space", boolean, since_2023_8), field("emitter_ids", list(i32)) }))), { version(2023, 8) }),
} --: is(M.layout_by_chunk_name, Map(String, ChunkLayout))

return M
