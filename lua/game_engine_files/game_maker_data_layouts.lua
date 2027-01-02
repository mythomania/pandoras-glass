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
local version_number = M.create_version_number

-- Building layouts --------------------------------------------------------------------------------

local function number_layout(number_encoding)
	--: is(number_encoding, DataNumberEncoding)
	--: returns(DataLayout)
	return { discriminator = "number", number_encoding = number_encoding }
end
local uint8_layout, uint16_layout, int16_layout, uint32_layout, int32_layout, uint64_layout, int64_layout, float32_layout, boolean_layout = number_layout("u8"), number_layout("u16"), number_layout("i16"), number_layout("u32"), number_layout("i32"), number_layout("u64"), number_layout("i64"), number_layout("f32"), number_layout("boolean")
local text_address_layout, following_data_address_layout = { discriminator = "text" }, { discriminator = "address of following data" } --: is(text_address_layout, DataLayout); is(following_data_address_layout, DataLayout)

local function layout_field(layout_field_name, field_layout, find_is_present)
	--: is(layout_field_name, String); is(field_layout, DataLayout); is(find_is_present, Optional(Function({ DataLayoutContext }, { Boolean })))
	--: returns(DataLayoutField)
	return { layout_field_name = layout_field_name, field_layout = field_layout, find_is_present = find_is_present }
end
local function record_layout(record_layout_fields)
	--: is(record_layout_fields, List(DataLayoutField))
	--: returns(DataLayout)
	return { discriminator = "record", record_layout_fields = record_layout_fields }
end
local function list_layout(list_item_layout)
	--: is(list_item_layout, DataLayout)
	--: returns(DataLayout)
	return { discriminator = "list", has_16_bit_count = false, list_item_layout = list_item_layout }
end
local function pointer_list_layout(pointed_item_layout)
	--: is(pointed_item_layout, DataLayout)
	--: returns(DataLayout)
	return { discriminator = "pointer list", pointed_item_layout = pointed_item_layout }
end
local function pointer_layout(pointer_target_layout)
	--: is(pointer_target_layout, DataLayout)
	--: returns(DataLayout)
	return { discriminator = "pointer", pointer_target_layout = pointer_target_layout }
end
local function repeated_layout_of(repeated_layout, find_repetition_count)
	--: is(repeated_layout, DataLayout); is(find_repetition_count, Function({ DataLayoutContext, DataChunkCursor }, { Number }))
	--: returns(DataLayout)
	return { discriminator = "repeated", repeated_layout = repeated_layout, find_repetition_count = find_repetition_count }
end
local function byte_range_layout(find_range_byte_count)
	--: is(find_range_byte_count, Function({ DataLayoutContext }, { Number }))
	--: returns(DataLayout)
	return { discriminator = "byte range", find_range_byte_count = find_range_byte_count }
end
local function choice_layout(choose_layout)
	--: is(choose_layout, Function({ DataLayoutContext, DataChunkCursor }, { Optional(DataLayout) }))
	--: returns(DataLayout)
	return { discriminator = "choice", choose_layout = choose_layout }
end
local function unread_layout(unread_data_description)
	--: is(unread_data_description, String)
	--: returns(DataLayout)
	return { discriminator = "unread", unread_data_description = unread_data_description }
end
local function special_layout(read_special_value)
	--: is(read_special_value, Function({ DataLayoutContext, DataChunkCursor }, { json.Json }))
	--: returns(DataLayout)
	return { discriminator = "special", read_special_value = read_special_value }
end

local function is_since_version(first_version_number)
	--: is(first_version_number, Number)
	--: returns(Function({ DataLayoutContext }, { Boolean }))
	return function(context) return context.layout_version_number >= first_version_number end
end
local function is_before_version(version_number)
	--: is(version_number, Number)
	--: returns(Function({ DataLayoutContext }, { Boolean }))
	return function(context) return context.layout_version_number < version_number end
end
local function is_since_version_without_long_term_support(first_version_number)
	--: is(first_version_number, Number)
	--: returns(Function({ DataLayoutContext }, { Boolean }))
	return function(context) return context.layout_version_number >= first_version_number and not context.is_long_term_support end
end
local function is_since_code_format(first_code_format_version)
	--: is(first_code_format_version, Number)
	--: returns(Function({ DataLayoutContext }, { Boolean }))
	return function(context) return context.code_format_version >= first_code_format_version end
end
local is_game_maker_2 = is_since_version(version_number(2))

local function get_number_field(context, field_name)
	--: is(context, DataLayoutContext); is(field_name, String)
	--: returns(Number)
	local value = context.read_fields[field_name]
	return type(value) == "number" and value or 0
end
local function get_count_from_field(field_name)
	--: is(field_name, String)
	--: returns(Function({ DataLayoutContext }, { Number }))
	return function(context) return get_number_field(context, field_name) end
end
local function get_fixed_count(repetition_count)
	--: is(repetition_count, Number)
	--: returns(Function({ DataLayoutContext }, { Number }))
	return function() return repetition_count end
end
local function fields_with_same_layout(prefixes, field_layout)
	--: is(prefixes, List(String)); is(field_layout, DataLayout)
	--: returns(List(DataLayoutField))
	local fields = {} --: is(fields, List(DataLayoutField))
	for index, name in ipairs(prefixes) do fields[index] = layout_field(name, field_layout) end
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
	return record_layout({
		layout_field("chunk_format_version", special_layout(function(_, cursor)
			cursor.align_read_position()
			if cursor.read_data_number("u32") ~= 1 then cursor.fail_as_other_layout() end
			return 1
		end)),
		layout_field("items", layout),
	})
end

-- General information -----------------------------------------------------------------------------

M.game_information_layout = record_layout({
	layout_field("is_debugger_disabled", uint8_layout), layout_field("code_format_version", uint8_layout), layout_field("padding", uint16_layout), layout_field("file_name", text_address_layout), layout_field("configuration", text_address_layout), layout_field("last_object_id", uint32_layout), layout_field("last_tile_id", uint32_layout), layout_field("game_id", uint32_layout),
	layout_field("direct_play_guid", byte_range_layout(get_fixed_count(16))), layout_field("name", text_address_layout), layout_field("version_major", uint32_layout), layout_field("version_minor", uint32_layout), layout_field("version_release", uint32_layout), layout_field("version_build", uint32_layout),
	layout_field("window_width", uint32_layout), layout_field("window_height", uint32_layout), layout_field("flags", uint32_layout), layout_field("license_crc32", uint32_layout), layout_field("license_md5", byte_range_layout(get_fixed_count(16))), layout_field("created_at_unix_seconds", uint64_layout), layout_field("display_name", text_address_layout),
	layout_field("active_targets", uint64_layout), layout_field("function_classifications", uint64_layout), layout_field("steam_app_id", int32_layout), layout_field("debugger_port", uint32_layout, is_since_code_format(14)), layout_field("room_order", list_layout(int32_layout)),
	layout_field("checked_random_numbers", byte_range_layout(get_fixed_count(40)), is_game_maker_2), layout_field("frames_per_second", float32_layout, is_game_maker_2), layout_field("allows_statistics", boolean_layout, is_game_maker_2), layout_field("game_guid", byte_range_layout(get_fixed_count(16)), is_game_maker_2),
}) --: is(M.game_information_layout, DataLayout)

local constants_layout = list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("value", text_address_layout) }))
local flags_options = record_layout({
	layout_field("format_marker", int32_layout), layout_field("shader_extension_version", int32_layout), layout_field("flags", uint64_layout), layout_field("scale", int32_layout), layout_field("window_color", uint32_layout), layout_field("color_depth", uint32_layout), layout_field("resolution", uint32_layout), layout_field("frequency", uint32_layout), layout_field("vertex_sync", uint32_layout), layout_field("priority", uint32_layout),
	layout_field("background_image_address", uint32_layout), layout_field("foreground_image_address", uint32_layout), layout_field("loading_image_address", uint32_layout), layout_field("loading_image_alpha", uint32_layout), layout_field("constants", constants_layout),
})
local boolean_options = record_layout(join_fields({
	fields_with_same_layout({ "full_screen", "interpolate_pixels", "use_new_audio", "no_border", "show_cursor" }, boolean_layout), { layout_field("scale", int32_layout) }, fields_with_same_layout({ "sizeable", "stay_on_top" }, boolean_layout), { layout_field("window_color", uint32_layout), layout_field("change_resolution", boolean_layout) },
	fields_with_same_layout({ "color_depth", "resolution", "frequency" }, uint32_layout), { layout_field("no_buttons", boolean_layout), layout_field("vertex_sync", uint32_layout) }, fields_with_same_layout({ "screen_key", "help_key", "quit_key", "save_key", "screenshot_key", "close_button" }, boolean_layout),
	{ layout_field("priority", uint32_layout) }, fields_with_same_layout({ "freeze", "show_progress" }, boolean_layout), fields_with_same_layout({ "background_image_address", "foreground_image_address", "loading_image_address" }, uint32_layout),
	{ layout_field("loading_image_is_transparent", boolean_layout), layout_field("loading_image_alpha", uint32_layout) }, fields_with_same_layout({ "scale_progress", "display_errors", "write_errors", "abort_on_errors", "treat_uninitialized_as_zero", "creation_event_order" }, boolean_layout), { layout_field("constants", constants_layout) },
}))
local options_layout = choice_layout(function(_, cursor) return cursor.peek_data_number("i32") == -2 ^ 31 and flags_options or boolean_options end)

-- Curves and sequences --------------------------------------------------------------

local curve_points = list_layout(record_layout({
	layout_field("x", float32_layout), layout_field("value", float32_layout), layout_field("bezier_x0", float32_layout, is_since_version(version_number(2, 3, 1))), layout_field("bezier_y0", float32_layout, is_since_version(version_number(2, 3, 1))), layout_field("bezier_x1", float32_layout, is_since_version(version_number(2, 3, 1))), layout_field("bezier_y1", float32_layout, is_since_version(version_number(2, 3, 1))),
	layout_field("padding", uint32_layout, is_before_version(version_number(2, 3, 1))),
}))
local curve_fields = { layout_field("graph_type", uint32_layout), layout_field("channels", list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("curve_type", uint32_layout), layout_field("iterations", uint32_layout), layout_field("points", curve_points) }))) } --: is(curve_fields, List(DataLayoutField))
local named_curve = record_layout(join_fields({ { layout_field("name", text_address_layout) }, curve_fields }))

local function keyframes(value_layout)
	--: is(value_layout, DataLayout)
	--: returns(DataLayout)
	return list_layout(record_layout({ layout_field("key", float32_layout), layout_field("length", float32_layout), layout_field("is_stretched", boolean_layout), layout_field("is_disabled", boolean_layout), layout_field("channels", list_layout(record_layout({ layout_field("channel", int32_layout), layout_field("value", value_layout) }))) }))
end
local function interpolated_keyframes(value_layout)
	--: is(value_layout, DataLayout)
	--: returns(DataLayout)
	return record_layout({ layout_field("interpolation", int32_layout), layout_field("keyframes", keyframes(record_layout({
		layout_field("value", value_layout), layout_field("has_own_curve", boolean_layout), layout_field("curve_id", int32_layout),
		layout_field("own_curve", record_layout(curve_fields), function(context) return context.read_fields.has_own_curve == true end),
	}))) })
end
local keyframes_by_track_type = {
	GMAudioTrack = keyframes(record_layout({ layout_field("sound_id", int32_layout), layout_field("always_zero", uint32_layout), layout_field("playback_mode", int32_layout) })),
	GMInstanceTrack = keyframes(int32_layout), GMGraphicTrack = keyframes(int32_layout), GMSequenceTrack = keyframes(int32_layout), GMSpriteFramesTrack = keyframes(int32_layout), GMBoolTrack = keyframes(int32_layout), GMParticleTrack = keyframes(int32_layout), GMStringTrack = keyframes(text_address_layout),
	GMColourTrack = interpolated_keyframes(int32_layout), GMRealTrack = interpolated_keyframes(float32_layout), GMAudioEffectTrack = interpolated_keyframes(float32_layout),
	GMTextTrack = keyframes(record_layout({ layout_field("text", text_address_layout), layout_field("is_wrapped", boolean_layout), layout_field("alignment", int32_layout), layout_field("font_id", int32_layout), layout_field("wrap_mode", int32_layout, is_since_version(version_number(2024, 14))), layout_field("origin", int32_layout, is_since_version(version_number(2024, 14))) })),
} --: is(keyframes_by_track_type, Map(String, DataLayout))
local track_layout = choice_layout(function() return nil end)
-- A track can contain tracks.
track_layout = record_layout({
	layout_field("track_type", text_address_layout), layout_field("name", text_address_layout), layout_field("builtin_name", int32_layout), layout_field("traits", int32_layout), layout_field("is_creation_track", boolean_layout), layout_field("tag_count", int32_layout), layout_field("owned_curve_count", int32_layout), layout_field("track_count", int32_layout),
	layout_field("tags", repeated_layout_of(int32_layout, get_count_from_field("tag_count"))), layout_field("owned_curves", repeated_layout_of(record_layout({ layout_field("resource_type", text_address_layout), layout_field("curve", named_curve) }), get_count_from_field("owned_curve_count"))),
	layout_field("tracks", repeated_layout_of(choice_layout(function() return track_layout end), get_count_from_field("track_count"))),
	layout_field("keyframes", choice_layout(function(context)
		local track_type = context.read_fields.track_type
		-- Groups and masks have none.
		return type(track_type) == "string" and keyframes_by_track_type[track_type] or record_layout({})
	end)),
})
local sequence_layout = record_layout({
	layout_field("name", text_address_layout), layout_field("playback", uint32_layout), layout_field("playback_speed", float32_layout), layout_field("playback_speed_type", uint32_layout), layout_field("length", float32_layout), layout_field("origin_x", int32_layout), layout_field("origin_y", int32_layout), layout_field("volume", float32_layout), layout_field("width", float32_layout, is_since_version(version_number(2024, 13))), layout_field("height", float32_layout, is_since_version(version_number(2024, 13))),
	layout_field("broadcast_messages", keyframes(list_layout(text_address_layout))), layout_field("tracks", list_layout(track_layout)), layout_field("functions", list_layout(record_layout({ layout_field("id", int32_layout), layout_field("name", text_address_layout) }))), layout_field("moments", keyframes(list_layout(text_address_layout))),
})

-- Sprites ------------------------------------------------------------------------------------------

local function calculate_mask_byte_count(context)
	--: is(context, DataLayoutContext)
	--: returns(Number)
	local width, height = get_number_field(context, "width"), get_number_field(context, "height")
	if context.layout_version_number >= version_number(2024, 6) then
		width, height = get_number_field(context, "margin_right") - get_number_field(context, "margin_left") + 1, get_number_field(context, "margin_bottom") - get_number_field(context, "margin_top") + 1
	end
	return math.floor((width + 7) / 8) * height * get_number_field(context, "collision_mask_count")
end
local function is_special_sprite(context)
	--: is(context, DataLayoutContext)
	--: returns(Boolean)
	return get_number_field(context, "special_sprite_marker") == -1
end
local function is_sprite_with_images(context)
	--: is(context, DataLayoutContext)
	--: returns(Boolean)
	return not is_special_sprite(context) or get_number_field(context, "sprite_type") == 0
end
local UNREAD_SPRITE_TYPES = { "a Flash animation", "a Spine animation", "a vector drawing" } --: is(UNREAD_SPRITE_TYPES, List(String))
local sprite_layout = record_layout({
	layout_field("name", text_address_layout), layout_field("width", uint32_layout), layout_field("height", uint32_layout), layout_field("margin_left", int32_layout), layout_field("margin_right", int32_layout), layout_field("margin_bottom", int32_layout), layout_field("margin_top", int32_layout), layout_field("is_transparent", boolean_layout), layout_field("is_smooth", boolean_layout), layout_field("is_preloaded", boolean_layout),
	layout_field("bounding_box_mode", uint32_layout), layout_field("collision_mask_type", uint32_layout), layout_field("origin_x", int32_layout), layout_field("origin_y", int32_layout),
	-- -1, or the number of images in a sprite without what follows here.
	layout_field("special_sprite_marker", int32_layout), layout_field("sprite_format_version", uint32_layout, is_special_sprite), layout_field("sprite_type", uint32_layout, is_special_sprite),
	layout_field("playback_speed", float32_layout, function(context) return is_special_sprite(context) and is_game_maker_2(context) end), layout_field("playback_speed_type", uint32_layout, function(context) return is_special_sprite(context) and is_game_maker_2(context) end),
	layout_field("sequence", pointer_layout(record_layout({ layout_field("sequence_format_version", uint32_layout), layout_field("sequence", sequence_layout) })), function(context) return get_number_field(context, "sprite_format_version") >= 2 and is_game_maker_2(context) end),
	layout_field("nine_slice", pointer_layout(record_layout({ layout_field("left", int32_layout), layout_field("top", int32_layout), layout_field("right", int32_layout), layout_field("bottom", int32_layout), layout_field("is_enabled", boolean_layout), layout_field("tile_modes", repeated_layout_of(int32_layout, get_fixed_count(5))) })), function(context) return get_number_field(context, "sprite_format_version") >= 3 and is_game_maker_2(context) end),
	layout_field("other_sprite_content", choice_layout(function(context)
		local description = UNREAD_SPRITE_TYPES[get_number_field(context, "sprite_type")]
		return description and unread_layout(description) or nil
	end), function(context) return not is_sprite_with_images(context) end),
	layout_field("image_count", uint32_layout, is_special_sprite), layout_field("image_addresses", repeated_layout_of(uint32_layout, function(context) return get_number_field(context, is_special_sprite(context) and "image_count" or "special_sprite_marker") end), is_sprite_with_images),
	layout_field("collision_mask_count", uint32_layout, is_sprite_with_images), layout_field("collision_masks", byte_range_layout(calculate_mask_byte_count), is_sprite_with_images),
})

-- Objects and rooms -------------------------------------------------------------------------------

local action_layout = record_layout({
	layout_field("library_id", uint32_layout), layout_field("id", uint32_layout), layout_field("kind", uint32_layout), layout_field("uses_relative", boolean_layout), layout_field("is_question", boolean_layout), layout_field("uses_apply_to", boolean_layout), layout_field("execution_type", uint32_layout), layout_field("name", text_address_layout), layout_field("code_id", int32_layout),
	layout_field("argument_count", uint32_layout), layout_field("who", int32_layout), layout_field("is_relative", boolean_layout), layout_field("is_not", boolean_layout), layout_field("always_zero", uint32_layout),
})
local object_layout = record_layout({
	layout_field("name", text_address_layout), layout_field("sprite_id", int32_layout), layout_field("is_visible", boolean_layout), layout_field("is_managed", boolean_layout, function(context) return context.layout_version_number >= version_number(2022, 5) and context.layout_version_number < version_number(2026, 1) end), layout_field("is_solid", boolean_layout),
	layout_field("depth", int32_layout), layout_field("is_persistent", boolean_layout), layout_field("parent_object_id", int32_layout), layout_field("mask_sprite_id", int32_layout), layout_field("uses_physics", boolean_layout), layout_field("is_sensor", boolean_layout), layout_field("collision_shape", uint32_layout), layout_field("density", float32_layout), layout_field("restitution", float32_layout),
	layout_field("collision_group", uint32_layout), layout_field("linear_damping", float32_layout), layout_field("angular_damping", float32_layout), layout_field("physics_vertex_count", int32_layout), layout_field("friction", float32_layout), layout_field("is_awake", boolean_layout), layout_field("is_kinematic", boolean_layout),
	layout_field("physics_vertices", repeated_layout_of(record_layout({ layout_field("x", float32_layout), layout_field("y", float32_layout) }), get_count_from_field("physics_vertex_count"))),
	-- By type of event.
	layout_field("events", pointer_list_layout(pointer_list_layout(record_layout({ layout_field("event_subtype", uint32_layout), layout_field("actions", pointer_list_layout(action_layout)) })))),
})

local effect_property = record_layout({ layout_field("kind", int32_layout), layout_field("name", text_address_layout), layout_field("value", text_address_layout) })
local effect_properties = list_layout(effect_property)
local instance_fields = {
	layout_field("x", int32_layout), layout_field("y", int32_layout), layout_field("object_id", int32_layout), layout_field("instance_id", uint32_layout), layout_field("creation_code_id", int32_layout), layout_field("scale_x", float32_layout), layout_field("scale_y", float32_layout), layout_field("image_speed", float32_layout, is_since_version(version_number(2, 2, 2, 302))), layout_field("image_index", int32_layout, is_since_version(version_number(2, 2, 2, 302))),
	layout_field("color", uint32_layout), layout_field("rotation", float32_layout), layout_field("precreation_code_id", int32_layout, is_since_code_format(16)),
} --: is(instance_fields, List(DataLayoutField))
local tile_layout = record_layout({
	layout_field("x", int32_layout), layout_field("y", int32_layout), layout_field("background_or_sprite_id", int32_layout), layout_field("source_x", int32_layout), layout_field("source_y", int32_layout), layout_field("width", uint32_layout), layout_field("height", uint32_layout), layout_field("depth", int32_layout), layout_field("instance_id", uint32_layout), layout_field("scale_x", float32_layout), layout_field("scale_y", float32_layout), layout_field("color", uint32_layout),
})
local function animated_instance_fields(resource_field_name)
	--: is(resource_field_name, String)
	--: returns(List(DataLayoutField))
	return {
		layout_field("name", text_address_layout), layout_field(resource_field_name, int32_layout), layout_field("x", int32_layout), layout_field("y", int32_layout), layout_field("scale_x", float32_layout), layout_field("scale_y", float32_layout), layout_field("color", uint32_layout), layout_field("animation_speed", float32_layout), layout_field("animation_speed_type", uint32_layout), layout_field("frame_index", float32_layout), layout_field("rotation", float32_layout),
	}
end
local sprite_instance_fields, sequence_instance_fields = animated_instance_fields("sprite_id"), animated_instance_fields("sequence_id")
local text_instance_fields = {
	layout_field("name", text_address_layout), layout_field("x", int32_layout), layout_field("y", int32_layout), layout_field("font_id", int32_layout), layout_field("scale_x", float32_layout), layout_field("scale_y", float32_layout), layout_field("rotation", float32_layout), layout_field("color", uint32_layout), layout_field("origin_x", float32_layout), layout_field("origin_y", float32_layout), layout_field("text", text_address_layout), layout_field("alignment", int32_layout),
	layout_field("character_spacing", float32_layout), layout_field("line_spacing", float32_layout), layout_field("paragraph_spacing", float32_layout, is_since_version(version_number(2024, 14))), layout_field("frame_width", float32_layout), layout_field("frame_height", float32_layout), layout_field("is_wrapped", boolean_layout), layout_field("wrap_mode", int32_layout, is_since_version(version_number(2024, 14))), layout_field("origin", int32_layout, is_since_version(version_number(2024, 14))),
} --: is(text_instance_fields, List(DataLayoutField))
local particle_system_instance = record_layout({
	layout_field("name", text_address_layout), layout_field("instance_id", int32_layout, is_since_version(version_number(2024, 14))), layout_field("particle_system_id", int32_layout), layout_field("x", int32_layout), layout_field("y", int32_layout), layout_field("scale_x", float32_layout), layout_field("scale_y", float32_layout), layout_field("color", uint32_layout), layout_field("rotation", float32_layout),
})

-- Since 2024.2, the tiles of a layer are runs: below 128, so many different tiles follow, and otherwise one that is repeated so many times, and once more.
local function read_compressed_tiles(context, cursor)
	--: is(context, DataLayoutContext); is(cursor, DataChunkCursor)
	--: returns(json.Json)
	local start_byte, width, height = cursor.get_read_position(), get_number_field(context, "width_in_tiles"), get_number_field(context, "height_in_tiles")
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
	[1] = record_layout({
		layout_field("is_visible", boolean_layout), layout_field("is_foreground", boolean_layout), layout_field("sprite_id", int32_layout), layout_field("is_tiled_horizontally", boolean_layout), layout_field("is_tiled_vertically", boolean_layout), layout_field("is_stretched", boolean_layout), layout_field("color", uint32_layout), layout_field("first_frame", float32_layout), layout_field("animation_speed", float32_layout), layout_field("animation_speed_type", uint32_layout),
	}),
	[2] = record_layout({ layout_field("instance_ids", list_layout(uint32_layout)) }),
	[3] = record_layout({
		layout_field("legacy_tiles", pointer_layout(pointer_list_layout(tile_layout))), layout_field("sprites", pointer_layout(pointer_list_layout(record_layout(sprite_instance_fields)))), layout_field("sequences", pointer_layout(pointer_list_layout(record_layout(sequence_instance_fields))), is_since_version(version_number(2, 3))),
		layout_field("nine_slices", pointer_layout(pointer_list_layout(record_layout(sprite_instance_fields))), function(context) return context.layout_version_number >= version_number(2, 3) and context.layout_version_number < version_number(2, 3, 2) end),
		layout_field("particle_systems", pointer_layout(pointer_list_layout(particle_system_instance)), is_since_version_without_long_term_support(version_number(2023, 2))), layout_field("texts", pointer_layout(pointer_list_layout(record_layout(text_instance_fields))), is_since_version(version_number(2024, 6))),
	}),
	[4] = record_layout({
		layout_field("tileset_id", int32_layout), layout_field("width_in_tiles", uint32_layout), layout_field("height_in_tiles", uint32_layout), layout_field("tiles", byte_range_layout(function(context) return get_number_field(context, "width_in_tiles") * get_number_field(context, "height_in_tiles") * 4 end), is_before_version(version_number(2024, 2))),
		layout_field("compressed_tiles", special_layout(read_compressed_tiles), is_since_version(version_number(2024, 2))),
	}),
	[6] = choice_layout(function(context) return context.layout_version_number < version_number(2022, 1) and record_layout({ layout_field("effect_type", text_address_layout), layout_field("effect_properties", effect_properties) }) or record_layout({}) end),
} --: is(layer_content_by_type, Map(Number, DataLayout))
-- Path layers have nothing else.
layer_content_by_type[0], layer_content_by_type[7] = record_layout({}), record_layout({})
local layer_layout = record_layout({
	layout_field("name", text_address_layout), layout_field("id", uint32_layout), layout_field("layer_type", uint32_layout), layout_field("depth", int32_layout), layout_field("offset_x", float32_layout), layout_field("offset_y", float32_layout), layout_field("speed_x", float32_layout), layout_field("speed_y", float32_layout), layout_field("is_visible", boolean_layout),
	layout_field("is_effect_enabled", boolean_layout, is_since_version(version_number(2022, 1))), layout_field("effect_type", text_address_layout, is_since_version(version_number(2022, 1))), layout_field("effect_properties", effect_properties, is_since_version(version_number(2022, 1))),
	layout_field("content", choice_layout(function(context) return layer_content_by_type[get_number_field(context, "layer_type")] end)),
})
local room_layout = record_layout({
	layout_field("name", text_address_layout), layout_field("caption", text_address_layout), layout_field("width", uint32_layout), layout_field("height", uint32_layout), layout_field("speed", uint32_layout), layout_field("is_persistent", boolean_layout), layout_field("background_color", uint32_layout), layout_field("draws_background_color", boolean_layout), layout_field("creation_code_id", int32_layout), layout_field("flags", uint32_layout),
	layout_field("backgrounds", pointer_layout(pointer_list_layout(record_layout({
		layout_field("is_enabled", boolean_layout), layout_field("is_foreground", boolean_layout), layout_field("background_id", int32_layout), layout_field("x", int32_layout), layout_field("y", int32_layout), layout_field("is_tiled_horizontally", int32_layout), layout_field("is_tiled_vertically", int32_layout), layout_field("speed_x", int32_layout), layout_field("speed_y", int32_layout), layout_field("is_stretched", boolean_layout),
	})))),
	layout_field("views", pointer_layout(pointer_list_layout(record_layout({
		layout_field("is_enabled", boolean_layout), layout_field("view_x", int32_layout), layout_field("view_y", int32_layout), layout_field("view_width", int32_layout), layout_field("view_height", int32_layout), layout_field("port_x", int32_layout), layout_field("port_y", int32_layout), layout_field("port_width", int32_layout), layout_field("port_height", int32_layout), layout_field("border_x", uint32_layout), layout_field("border_y", uint32_layout),
		layout_field("speed_x", int32_layout), layout_field("speed_y", int32_layout), layout_field("object_id", int32_layout),
	})))),
	layout_field("instances", pointer_layout(pointer_list_layout(record_layout(instance_fields)))), layout_field("tiles", pointer_layout(pointer_list_layout(tile_layout))), layout_field("instance_creation_order", pointer_layout(list_layout(uint32_layout)), is_since_version(version_number(2024, 13))), layout_field("has_physics_world", boolean_layout), layout_field("physics_top", uint32_layout), layout_field("physics_left", uint32_layout), layout_field("physics_right", uint32_layout),
	layout_field("physics_bottom", uint32_layout), layout_field("gravity_x", float32_layout), layout_field("gravity_y", float32_layout), layout_field("meters_per_pixel", float32_layout), layout_field("layers", pointer_layout(pointer_list_layout(layer_layout)), is_game_maker_2), layout_field("sequences", pointer_layout(list_layout(int32_layout)), is_since_version(version_number(2, 3))),
})

-- User interface layers (2024.13) -----------------------------------------------------------------

local flexible_length = record_layout({ layout_field("value", float32_layout), layout_field("unit", int32_layout) })
local container_fields = join_fields({
	fields_with_same_layout({ "align_items", "direction", "wrap", "align_content" }, int32_layout), fields_with_same_layout({ "row_gap", "column_gap" }, float32_layout), fields_with_same_layout({ "padding_left", "padding_right", "padding_top", "padding_bottom" }, flexible_length), fields_with_same_layout({ "justify_content", "layout_direction" }, int32_layout),
})
local placement_fields = { layout_field("is_visible", boolean_layout), layout_field("anchor", int32_layout), layout_field("stretches_width", boolean_layout), layout_field("stretches_height", boolean_layout), layout_field("is_tiled_horizontally", boolean_layout), layout_field("is_tiled_vertically", boolean_layout), layout_field("keeps_aspect_ratio", boolean_layout) } --: is(placement_fields, List(DataLayoutField))
local node_content_by_type = {
	[0] = record_layout(join_fields({ { layout_field("name", text_address_layout), layout_field("draw_space", int32_layout), layout_field("is_visible", boolean_layout) }, container_fields })),
	[1] = record_layout(join_fields({
		{ layout_field("name", text_address_layout) }, fields_with_same_layout({ "width", "height", "minimum_width", "minimum_height", "maximum_width", "maximum_height", "offset_left", "offset_right", "offset_top", "offset_bottom" }, flexible_length),
		{ layout_field("clips_contents", boolean_layout), layout_field("position_type", int32_layout), layout_field("align_self", int32_layout) }, fields_with_same_layout({ "margin_left", "margin_right", "margin_top", "margin_bottom" }, flexible_length), { layout_field("grow", float32_layout), layout_field("shrink", float32_layout) }, container_fields,
	})),
	[3] = record_layout(join_fields({ instance_fields, placement_fields })), [4] = record_layout(join_fields({ sequence_instance_fields, placement_fields })), [5] = record_layout(join_fields({ sprite_instance_fields, placement_fields })), [6] = record_layout(join_fields({ text_instance_fields, placement_fields })),
	[7] = record_layout({ layout_field("is_enabled", boolean_layout), layout_field("effect_type", text_address_layout), layout_field("effect_properties", pointer_list_layout(effect_property)) }),
} --: is(node_content_by_type, Map(Number, DataLayout))
local interface_node_layout = choice_layout(function() return nil end)
interface_node_layout = record_layout({
	layout_field("node_type", int32_layout),
	layout_field("content", choice_layout(function(context)
		local content_layout = node_content_by_type[get_number_field(context, "node_type")]
		return content_layout and pointer_layout(content_layout) or nil
	end)),
	layout_field("children", pointer_list_layout(choice_layout(function() return interface_node_layout end))),
})

-- Shaders and textures ----------------------------------------------------------------------------

local SHADER_PROGRAM_NAMES = { "hlsl11_vertex", "hlsl11_pixel", "pssl_vertex", "pssl_pixel", "cg_vita_vertex", "cg_vita_pixel", "cg_ps3_vertex", "cg_ps3_pixel" } --: is(SHADER_PROGRAM_NAMES, List(String))
-- The addresses of the compiled programs are in the record, and they end where the next one begins.
local function read_shader_programs(context, cursor)
	--: is(context, DataLayoutContext); is(cursor, DataChunkCursor)
	--: returns(json.Json)
	local program_fields, starts = {}, {} --: is(program_fields, Map(String, json.Json)); is(starts, List(Number))
	for _, program_name in ipairs(SHADER_PROGRAM_NAMES) do
		local start_byte = get_number_field(context, program_name .. "_address")
		if start_byte ~= 0 then starts[#starts + 1] = start_byte end
	end
	starts[#starts + 1] = cursor.get_item_end()
	local index = 1
	for _, program_name in ipairs(SHADER_PROGRAM_NAMES) do
		local start_byte = get_number_field(context, program_name .. "_address")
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
	return context.code_format_version > 13 and get_number_field(context, "shader_format_version") >= 2
end
local shader_layout = record_layout({
	layout_field("name", text_address_layout), layout_field("shader_type", uint32_layout), layout_field("glsl_es_vertex", text_address_layout), layout_field("glsl_es_fragment", text_address_layout), layout_field("glsl_vertex", text_address_layout), layout_field("glsl_fragment", text_address_layout), layout_field("hlsl9_vertex", text_address_layout), layout_field("hlsl9_fragment", text_address_layout), layout_field("hlsl11_vertex_address", uint32_layout), layout_field("hlsl11_pixel_address", uint32_layout),
	layout_field("vertex_attributes", list_layout(text_address_layout)), layout_field("shader_format_version", int32_layout, is_since_code_format(14)), layout_field("pssl_vertex_address", uint32_layout, is_since_code_format(14)), layout_field("pssl_vertex_byte_count", uint32_layout, is_since_code_format(14)), layout_field("pssl_pixel_address", uint32_layout, is_since_code_format(14)),
	layout_field("pssl_pixel_byte_count", uint32_layout, is_since_code_format(14)), layout_field("cg_vita_vertex_address", uint32_layout, is_since_code_format(14)), layout_field("cg_vita_vertex_byte_count", uint32_layout, is_since_code_format(14)), layout_field("cg_vita_pixel_address", uint32_layout, is_since_code_format(14)), layout_field("cg_vita_pixel_byte_count", uint32_layout, is_since_code_format(14)),
	layout_field("cg_ps3_vertex_address", uint32_layout, is_shader_for_ps3), layout_field("cg_ps3_vertex_byte_count", uint32_layout, is_shader_for_ps3), layout_field("cg_ps3_pixel_address", uint32_layout, is_shader_for_ps3), layout_field("cg_ps3_pixel_byte_count", uint32_layout, is_shader_for_ps3), layout_field("compiled_programs", special_layout(read_shader_programs)),
})

local font_layout = record_layout({
	-- Since 2.3, the size is the negative of a floating-point number.
	layout_field("name", text_address_layout), layout_field("display_name", text_address_layout), layout_field("size", uint32_layout), layout_field("is_bold", boolean_layout), layout_field("is_italic", boolean_layout), layout_field("first_character", uint16_layout), layout_field("character_set", uint8_layout), layout_field("antialiasing", uint8_layout), layout_field("last_character", uint32_layout), layout_field("texture_item_address", uint32_layout),
	layout_field("scale_x", float32_layout), layout_field("scale_y", float32_layout), layout_field("ascender_offset", int32_layout, is_since_code_format(17)), layout_field("ascender", uint32_layout, is_since_version(version_number(2022, 2))), layout_field("signed_distance_field_spread", uint32_layout, is_since_version_without_long_term_support(version_number(2023, 2))), layout_field("line_height", uint32_layout, is_since_version(version_number(2023, 6))),
	layout_field("glyphs", pointer_list_layout(record_layout({
		layout_field("character", uint16_layout), layout_field("source_x", uint16_layout), layout_field("source_y", uint16_layout), layout_field("source_width", uint16_layout), layout_field("source_height", uint16_layout), layout_field("shift", int16_layout), layout_field("offset", int16_layout), layout_field("always_zero", int16_layout, is_since_version(version_number(2024, 11))),
		layout_field("kernings", { discriminator = "list", has_16_bit_count = true, list_item_layout = record_layout({ layout_field("character", int16_layout), layout_field("shift_change", int16_layout) }) }),
	}))),
})
local tileset_layout = record_layout({
	layout_field("name", text_address_layout), layout_field("is_transparent", boolean_layout), layout_field("is_smooth", boolean_layout), layout_field("is_preloaded", boolean_layout), layout_field("texture_item_address", uint32_layout), layout_field("tileset_format_version", uint32_layout, is_game_maker_2), layout_field("tile_width", uint32_layout, is_game_maker_2), layout_field("tile_height", uint32_layout, is_game_maker_2),
	layout_field("tile_separation_x", uint32_layout, is_since_version(version_number(2024, 14, 1))), layout_field("tile_separation_y", uint32_layout, is_since_version(version_number(2024, 14, 1))), layout_field("output_border_x", uint32_layout, is_game_maker_2), layout_field("output_border_y", uint32_layout, is_game_maker_2), layout_field("column_count", uint32_layout, is_game_maker_2), layout_field("frame_count", uint32_layout, is_game_maker_2),
	layout_field("tile_count", uint32_layout, is_game_maker_2), layout_field("exported_sprite_id", int32_layout, is_game_maker_2), layout_field("frame_duration_microseconds", int64_layout, is_game_maker_2),
	layout_field("tile_ids", repeated_layout_of(uint32_layout, function(context) return get_number_field(context, "tile_count") * get_number_field(context, "frame_count") end), is_game_maker_2),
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
local code_entry_layout = record_layout({
	layout_field("name", text_address_layout), layout_field("code_byte_count", uint32_layout), layout_field("instructions", byte_range_layout(get_count_from_field("code_byte_count")), is_code_inside), layout_field("local_variable_count", uint16_layout, is_code_apart), layout_field("argument_count_and_flag", uint16_layout, is_code_apart),
	-- Functions in a script have the same instructions as the script, and begin somewhere in them.
	layout_field("instructions", special_layout(function(context, cursor)
		local position, byte_count = cursor.get_read_position(), get_number_field(context, "code_byte_count")
		local start_byte = position + cursor.read_data_number("i32")
		if byte_count > 0 then cursor.claim_shared_bytes(start_byte, byte_count) end
		return { discriminator = "object", fields = { range_start_byte = start_byte, range_byte_count = byte_count } }
	end), is_code_apart),
	layout_field("first_instruction_offset", uint32_layout, is_code_apart),
})
-- Returns how many items of this size still fit into the chunk.
local function get_count_until_end(item_byte_count)
	--: is(item_byte_count, Number)
	--: returns(Function({ DataLayoutContext, DataChunkCursor }, { Number }))
	return function(_, cursor) return math.floor((cursor.get_item_end() - cursor.get_read_position()) / item_byte_count) end
end
-- first_occurrence_address: Of an instruction. Each says where the next one is that uses the same variable or function. -1 if there is none.
local variables_layout = choice_layout(function(context)
	if not is_code_apart(context) then return record_layout({ layout_field("variables", repeated_layout_of(record_layout({ layout_field("name", text_address_layout), layout_field("occurrence_count", uint32_layout), layout_field("first_occurrence_address", int32_layout) }), get_count_until_end(12))) }) end
	return record_layout({
		layout_field("instance_variable_count", uint32_layout), layout_field("largest_instance_variable_count", uint32_layout), layout_field("largest_local_variable_count", uint32_layout),
		layout_field("variables", repeated_layout_of(record_layout({ layout_field("name", text_address_layout), layout_field("scope", int32_layout), layout_field("id", int32_layout), layout_field("occurrence_count", uint32_layout), layout_field("first_occurrence_address", int32_layout) }), get_count_until_end(20))),
	})
end)
local function_record = record_layout({ layout_field("name", text_address_layout), layout_field("occurrence_count", uint32_layout), layout_field("first_occurrence_address", int32_layout) })
local functions_layout = choice_layout(function(context)
	if not is_code_apart(context) then return record_layout({ layout_field("functions", repeated_layout_of(function_record, get_count_until_end(12))) }) end
	return record_layout({
		layout_field("functions", list_layout(function_record)),
		layout_field("local_variables_of_code", list_layout(record_layout({ layout_field("local_variable_count", uint32_layout), layout_field("code_name", text_address_layout), layout_field("local_variables", repeated_layout_of(record_layout({ layout_field("index", uint32_layout), layout_field("name", text_address_layout) }), get_count_from_field("local_variable_count"))) })), is_before_version(version_number(2024, 8))),
	})
end)

-- Extensions and particles ------------------------------------------------------------------------

local extension_files = pointer_list_layout(record_layout({
	layout_field("file_name", text_address_layout), layout_field("cleanup_script", text_address_layout), layout_field("initialization_script", text_address_layout), layout_field("kind", uint32_layout),
	layout_field("functions", pointer_list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("id", uint32_layout), layout_field("kind", uint32_layout), layout_field("result_type", uint32_layout), layout_field("external_name", text_address_layout), layout_field("argument_types", list_layout(uint32_layout)) }))),
}))
local extension_layout = record_layout({
	layout_field("folder_name", text_address_layout), layout_field("name", text_address_layout), layout_field("version", text_address_layout, is_since_version(version_number(2023, 4))), layout_field("class_name", text_address_layout), layout_field("files", extension_files, is_before_version(version_number(2022, 6))), layout_field("files", pointer_layout(extension_files), is_since_version(version_number(2022, 6))),
	layout_field("options", pointer_layout(pointer_list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("value", text_address_layout), layout_field("kind", uint32_layout) }))), is_since_version(version_number(2022, 6))),
})
local function has_product_ids(context)
	--: is(context, DataLayoutContext)
	--: returns(Boolean)
	return is_game_maker_2(context) or context.engine_build_number >= 1773 or context.engine_build_number == 1559
end
local extensions_layout = record_layout({ layout_field("items", pointer_list_layout(extension_layout)), layout_field("product_ids", byte_range_layout(function(context)
	local items = context.read_fields.items
	return 16 * (type(items) == "table" and items.discriminator == "list" and #items.items or 0)
end), has_product_ids) })

local since_2023_4, since_2023_6, since_2023_8, before_2023_8 = is_since_version(version_number(2023, 4)), is_since_version(version_number(2023, 6)), is_since_version(version_number(2023, 8)), is_before_version(version_number(2023, 8))
local function with_presence(fields, find_is_present)
	--: is(fields, List(DataLayoutField)); is(find_is_present, Function({ DataLayoutContext }, { Boolean }))
	--: returns(List(DataLayoutField))
	local present_fields = {} --: is(present_fields, List(DataLayoutField))
	for index, one_field in ipairs(fields) do present_fields[index] = layout_field(one_field.layout_field_name, one_field.field_layout, find_is_present) end
	return present_fields
end
local particle_emitter = record_layout(join_fields({
	{ layout_field("name", text_address_layout), layout_field("is_enabled", boolean_layout, since_2023_6), layout_field("emit_mode", int32_layout), layout_field("particle_count", int32_layout, before_2023_8) },
	with_presence({ layout_field("particle_count", float32_layout), layout_field("is_particle_count_relative", boolean_layout), layout_field("delay_minimum", float32_layout), layout_field("delay_maximum", float32_layout), layout_field("delay_unit", int32_layout), layout_field("interval_minimum", float32_layout), layout_field("interval_maximum", float32_layout), layout_field("interval_unit", int32_layout) }, since_2023_8),
	{ layout_field("distribution", int32_layout), layout_field("shape", int32_layout) }, fields_with_same_layout({ "region_x", "region_y", "region_width", "region_height", "rotation" }, float32_layout), { layout_field("sprite_id", int32_layout), layout_field("texture", int32_layout), layout_field("frame_index", float32_layout) },
	with_presence(fields_with_same_layout({ "is_animated", "is_stretched", "has_random_frame" }, boolean_layout), since_2023_4), fields_with_same_layout({ "start_color", "middle_color", "end_color" }, uint32_layout), { layout_field("has_additive_blending", boolean_layout) }, fields_with_same_layout({ "lifetime_minimum", "lifetime_maximum", "scale_x", "scale_y" }, float32_layout),
	with_presence(fields_with_same_layout({ "size_minimum_x", "size_maximum_x", "size_minimum_y", "size_maximum_y", "size_increase_x", "size_increase_y", "size_wiggle_x", "size_wiggle_y" }, float32_layout), since_2023_8),
	with_presence(fields_with_same_layout({ "size_minimum", "size_maximum", "size_increase", "size_wiggle" }, float32_layout), before_2023_8),
	fields_with_same_layout({ "speed_minimum", "speed_maximum", "speed_increase", "speed_wiggle", "gravity_force", "gravity_direction", "direction_minimum", "direction_maximum", "direction_increase", "direction_wiggle", "orientation_minimum", "orientation_maximum", "orientation_increase", "orientation_wiggle" }, float32_layout),
	{ layout_field("is_orientation_relative", boolean_layout), layout_field("emitter_id_on_death", int32_layout), layout_field("particle_count_on_death", int32_layout), layout_field("emitter_id_on_update", int32_layout), layout_field("particle_count_on_update", int32_layout) },
}))

-- All chunks --------------------------------------------------------------------------------------

local function create_chunk_layout(chunk_root_layout, layout_version_candidates)
	--: is(chunk_root_layout, DataLayout); is(layout_version_candidates, Optional(List(Number)))
	--: returns(ChunkLayout)
	return { chunk_root_layout = chunk_root_layout, layout_version_candidates = layout_version_candidates or {} }
end
local texture_group_resources = pointer_layout(list_layout(int32_layout))
-- STRG, with all strings, isn't here, nor is GEN8, which has the game information.
M.layout_by_chunk_name = {
	OPTN = create_chunk_layout(options_layout),
	DAFL = create_chunk_layout(record_layout({})),
	LANG = create_chunk_layout(record_layout({
		layout_field("unknown_number", uint32_layout), layout_field("language_count", uint32_layout), layout_field("entry_count", uint32_layout), layout_field("entry_ids", repeated_layout_of(text_address_layout, get_count_from_field("entry_count"))), layout_field("language_texts", choice_layout(function(context)
			local entry_count = get_number_field(context, "entry_count")
			return repeated_layout_of(record_layout({ layout_field("name", text_address_layout), layout_field("region", text_address_layout), layout_field("entries", repeated_layout_of(text_address_layout, get_fixed_count(entry_count))) }), get_fixed_count(get_number_field(context, "language_count")))
		end)),
	})),
	EXTN = create_chunk_layout(extensions_layout, { version_number(2022, 6), version_number(2023, 4) }),
	SOND = create_chunk_layout(pointer_list_layout(record_layout({
		layout_field("name", text_address_layout), layout_field("flags", uint32_layout), layout_field("file_type", text_address_layout), layout_field("file_name", text_address_layout), layout_field("effects", uint32_layout), layout_field("volume", float32_layout), layout_field("pitch", float32_layout), layout_field("audio_group_id_or_preload_flag", int32_layout), layout_field("audio_id", int32_layout), layout_field("length_in_seconds", float32_layout, is_since_version(version_number(2024, 6))),
	})), { version_number(2024, 6) }),
	AGRP = create_chunk_layout(pointer_list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("path", text_address_layout, is_since_version(version_number(2024, 14))) })), { version_number(2024, 14) }),
	SPRT = create_chunk_layout(pointer_list_layout(sprite_layout), { version_number(2, 3, 1), version_number(2024, 6), version_number(2024, 13), version_number(2024, 14) }),
	BGND = create_chunk_layout(pointer_list_layout(tileset_layout), { version_number(2024, 14, 1) }),
	PATH = create_chunk_layout(pointer_list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("is_smooth", boolean_layout), layout_field("is_closed", boolean_layout), layout_field("precision", uint32_layout), layout_field("points", list_layout(record_layout({ layout_field("x", float32_layout), layout_field("y", float32_layout), layout_field("speed", float32_layout) }))) }))),
	SCPT = create_chunk_layout(pointer_list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("code_id_and_constructor_flag", uint32_layout) }))),
	GLOB = create_chunk_layout(list_layout(int32_layout)), GMEN = create_chunk_layout(list_layout(int32_layout)),
	SHDR = create_chunk_layout(pointer_list_layout(shader_layout)),
	FONT = create_chunk_layout(record_layout({ layout_field("items", pointer_list_layout(font_layout)), layout_field("padding", byte_range_layout(get_fixed_count(512)), is_before_version(version_number(2024, 14))) }), { version_number(2022, 2), version_number(2023, 2), version_number(2023, 6), version_number(2024, 11), version_number(2024, 14) }),
	TMLN = create_chunk_layout(pointer_list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("moment_count", uint32_layout), layout_field("moments", repeated_layout_of(record_layout({ layout_field("step", uint32_layout), layout_field("actions", pointer_layout(pointer_list_layout(action_layout))) }), get_count_from_field("moment_count"))) }))),
	OBJT = create_chunk_layout(pointer_list_layout(object_layout), { version_number(2022, 5), version_number(2026, 1) }),
	ROOM = create_chunk_layout(pointer_list_layout(room_layout), { version_number(2, 2, 2, 302), version_number(2, 3), version_number(2, 3, 2), version_number(2022, 1), version_number(2023, 2), version_number(2024, 2), version_number(2024, 6), version_number(2024, 13), version_number(2024, 14) }),
	UILR = create_chunk_layout(pointer_list_layout(interface_node_layout), { version_number(2024, 14) }),
	TPAG = create_chunk_layout(pointer_list_layout(record_layout(join_fields({ fields_with_same_layout({ "source_x", "source_y", "source_width", "source_height", "target_x", "target_y", "target_width", "target_height", "bounding_width", "bounding_height" }, uint16_layout), { layout_field("texture_page_id", int16_layout) } })))),
	EMBI = create_chunk_layout(with_format_version(list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("texture_item_address", uint32_layout) })))),
	TGIN = create_chunk_layout(with_format_version(pointer_list_layout(record_layout({
		layout_field("name", text_address_layout), layout_field("folder", text_address_layout, is_since_version(version_number(2022, 9))), layout_field("file_extension", text_address_layout, is_since_version(version_number(2022, 9))), layout_field("load_type", int32_layout, is_since_version(version_number(2022, 9))), layout_field("texture_page_ids", texture_group_resources), layout_field("sprite_ids", texture_group_resources),
		layout_field("spine_sprite_ids", texture_group_resources, function(context) return context.layout_version_number < version_number(2023, 1) or context.is_long_term_support end), layout_field("font_ids", texture_group_resources), layout_field("tileset_ids", texture_group_resources),
	}))), { version_number(2022, 9), version_number(2023, 1) }),
	CODE = create_chunk_layout(pointer_list_layout(code_entry_layout)), VARI = create_chunk_layout(variables_layout), FUNC = create_chunk_layout(functions_layout, { version_number(2024, 8) }),
	TXTR = create_chunk_layout(pointer_list_layout(record_layout({
		layout_field("scaled", uint32_layout), layout_field("generated_mipmap_count", uint32_layout, is_since_version(version_number(2, 0, 6))), layout_field("image_byte_count", uint32_layout, is_since_version(version_number(2022, 3))), layout_field("width", int32_layout, is_since_version(version_number(2022, 9))), layout_field("height", int32_layout, is_since_version(version_number(2022, 9))), layout_field("index_in_texture_group", int32_layout, is_since_version(version_number(2022, 9))),
		layout_field("image_start_byte", following_data_address_layout),
	})), { version_number(2, 0, 6), version_number(2022, 3), version_number(2022, 9) }),
	AUDO = create_chunk_layout(pointer_list_layout(record_layout({ layout_field("audio_byte_count", uint32_layout), layout_field("audio", byte_range_layout(get_count_from_field("audio_byte_count"))) }))),
	ACRV = create_chunk_layout(with_format_version(pointer_list_layout(named_curve)), { version_number(2, 3, 1) }),
	SEQN = create_chunk_layout(with_format_version(pointer_list_layout(sequence_layout)), { version_number(2, 3, 1), version_number(2024, 13), version_number(2024, 14) }),
	TAGS = create_chunk_layout(with_format_version(record_layout({ layout_field("tags", list_layout(text_address_layout)), layout_field("tags_by_resource", pointer_list_layout(record_layout({ layout_field("resource_id", int32_layout), layout_field("tags", list_layout(text_address_layout)) }))) }))),
	FEAT = create_chunk_layout(list_layout(text_address_layout)),
	FEDS = create_chunk_layout(with_format_version(pointer_list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("value", text_address_layout) })))),
	PSEM = create_chunk_layout(with_format_version(pointer_list_layout(particle_emitter)), { version_number(2023, 4), version_number(2023, 6), version_number(2023, 8) }),
	PSYS = create_chunk_layout(with_format_version(pointer_list_layout(record_layout({ layout_field("name", text_address_layout), layout_field("origin_x", int32_layout), layout_field("origin_y", int32_layout), layout_field("draw_order", int32_layout), layout_field("uses_global_space", boolean_layout, since_2023_8), layout_field("emitter_ids", list_layout(int32_layout)) }))), { version_number(2023, 8) }),
} --: is(M.layout_by_chunk_name, Map(String, ChunkLayout))

return M
