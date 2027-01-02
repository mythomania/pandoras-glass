-- Lists the metadata of a font file for the metadata viewer (pdog.viewers.metadata).
local characters = require("font.characters")
local entries = require("image.metadata.entries")
local faces = require("font.font_face")
local features_of = require("font.opentype_features")
local json = require("web.json")
local names = require("unicode.character_names")
local readings = require("font.font_reader")

local M = {}

--: local Json = json.Json
--: local Entry = entries.MetadataEntry
-- read(address, callback): Describes the first font of a file and lists the names of the others. Calls callback(entries), or
-- callback(nil, error_message).
--: ReadFontMetadata = Function({ String, Function({ Optional(List(Entry)), Optional(String) }, {}) }, {})
--: local disk = require("pdog.disk")
--: FontMetadataOptions = { reader = readings.FontReader, path_from_address = Function({ String }, { Optional(String) }), get_character_names = Function({}, { names.CharacterNames }) }
--: extends(FontMetadataOptions, disk.DiskPathFromAddressNeed)
--: is_data_type(FontMetadataOptions)

-- Objects with the same fields, which are shown as a table.
local function rows(name, groups)
	--: is(name, String); is(groups, List(List(Entry)))
	--: returns(Entry)
	local serialized_groups = {} --: is(serialized_groups, List(String))
	for i, one in ipairs(groups) do serialized_groups[i] = entries.serialize_entries(one) end
	return entries.create_json_entry(name, "[" .. table.concat(serialized_groups, ",") .. "]")
end
local function number(name, value)
	--: is(name, String); is(value, Number)
	--: returns(Entry)
	return entries.create_json_entry(name, json.serialize(value))
end

local function list_metadata_sections(face, face_names, character_names)
	--: is(face, faces.FaceDescription); is(face_names, List(String)); is(character_names, names.CharacterNames)
	--: returns(List(Entry))
	local name_entries, measure_entries, axes, styles, features, blocks = {}, { number("Glyphs", face.glyph_count), number("Characters", face.character_count), number("Units per em", face.units_per_em), number("Ascender", face.ascender), number("Descender", face.descender) }, {}, {}, {}, {}
	--: is(name_entries, List(Entry)); is(measure_entries, List(Entry)); is(axes, List(List(Entry))); is(styles, List(List(Entry))); is(features, List(List(Entry))); is(blocks, List(List(Entry)))
	for _, one in ipairs({ { "Family", face.family_name }, { "Style", face.style_name }, { "Version", face.version }, { "Manufacturer", face.manufacturer }, { "Designer", face.designer }, { "Description", face.description }, { "Copyright", face.copyright },
		{ "License", face.license }, { "License URL", face.license_url } }) do entries.add_text(name_entries, one[1], one[2]) end
	for i, one in ipairs(face.variation_axes) do axes[i] = { entries.create_text_entry("Tag", one.axis_tag), entries.create_text_entry("Name", one.axis_name), number("Minimum", one.min_axis_value), number("Default", one.default_axis_value), number("Maximum", one.max_axis_value) } end
	for i, one in ipairs(face.named_instances) do
		local instance_entries = { entries.create_text_entry("Name", one.instance_name) } --: is(instance_entries, List(Entry))
		for _, axis in ipairs(face.variation_axes) do instance_entries[#instance_entries + 1] = number(axis.axis_tag, one.value_by_axis_tag[axis.axis_tag] or axis.default_axis_value) end
		styles[i] = instance_entries
	end
	local labels = {} --: is(labels, Map(String, String))
	for _, one in ipairs(features_of.list_selectable_features(face.font_features)) do labels[one.selectable_feature_tag] = one.feature_label end
	for i, one in ipairs(face.font_features) do features[i] = { entries.create_text_entry("Tag", one.feature_tag), entries.create_text_entry("Name", labels[one.feature_tag] or one.feature_name) } end
	for i, one in ipairs(characters.list_block_sections(face.code_point_ranges, character_names.blocks)) do blocks[i] = { entries.create_text_entry("Block", one.section_block_name), number("Characters", one.character_count) } end
	local sections = { entries.create_group_entry("Names", name_entries), entries.create_group_entry("Measures", measure_entries) } --: is(sections, List(Entry))
	local function add(name, groups)
		--: is(name, String); is(groups, List(List(Entry)))
		--: returns()
		if #groups > 0 then sections[#sections + 1] = rows(name, groups) end
	end
	add("Axes", axes)
	add("Styles", styles)
	add("OpenType features", features)
	add("Unicode blocks", blocks)
	if #face_names > 1 then
		local json_names = {} --: is(json_names, List(Json))
		for i, one in ipairs(face_names) do json_names[i] = one end
		sections[#sections + 1] = entries.create_json_entry("Fonts in this collection", json.serialize({ discriminator = "list", items = json_names }))
	end
	return sections
end

function M.create_font_metadata_reader(options)
	--: is(options, FontMetadataOptions)
	--: returns(ReadFontMetadata)
	local function read(address, callback)
		--: is(address, String); is(callback, Function({ Optional(List(Entry)), Optional(String) }, {}))
		local path = options.path_from_address(address)
		if not path then return callback(nil, "it isn't a file on this computer") end
		options.reader.open_font_file(path, function(font, error_message)
			if not font then return callback(nil, error_message) end
			local opened_font = font
			opened_font.select_face(1, function(face, face_error_message)
				if not face then
					opened_font.close_font()
					return callback(nil, face_error_message)
				end
				local function finish(face_names)
					--: is(face_names, List(String))
					--: returns()
					opened_font.close_font()
					callback(list_metadata_sections(face, face_names, options.get_character_names()), nil)
				end
				if opened_font.face_count > 1 then opened_font.read_face_names(finish) else finish({}) end
			end)
		end)
	end
	--: is(read, ReadFontMetadata)
	return read
end

return M
