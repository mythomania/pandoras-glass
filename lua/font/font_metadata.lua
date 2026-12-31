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
--: FontMetadataOptions = { reader = readings.FontReader, path_from_address = Function({ String }, { Optional(String) }), get_character_names = Function({}, { names.CharacterNames }) }

-- Objects with the same fields, which are shown as a table.
local function rows(name, all)
	--: is(name, String); is(all, List(List(Entry)))
	--: returns(Entry)
	local out = {} --: is(out, List(String))
	for i, one in ipairs(all) do out[i] = entries.serialize_entries(one) end
	return entries.create_json_entry(name, "[" .. table.concat(out, ",") .. "]")
end
local function number(name, value)
	--: is(name, String); is(value, Number)
	--: returns(Entry)
	return entries.create_json_entry(name, json.serialize(value))
end

function M.list_metadata_sections(face, all_names, known)
	--: is(face, faces.FaceDescription); is(all_names, List(String)); is(known, names.CharacterNames)
	--: returns(List(Entry))
	local called, measures, axes, styles, features, blocks = {}, { number("Glyphs", face.glyph_count), number("Characters", face.character_count), number("Units per em", face.units_per_em), number("Ascender", face.ascender), number("Descender", face.descender) }, {}, {}, {}, {}
	--: is(called, List(Entry)); is(measures, List(Entry)); is(axes, List(List(Entry))); is(styles, List(List(Entry))); is(features, List(List(Entry))); is(blocks, List(List(Entry)))
	for _, one in ipairs({ { "Family", face.family_name }, { "Style", face.style_name }, { "Version", face.version }, { "Manufacturer", face.manufacturer }, { "Designer", face.designer }, { "Description", face.description }, { "Copyright", face.copyright },
		{ "License", face.license }, { "License URL", face.license_url } }) do entries.add_text(called, one[1], one[2]) end
	for i, one in ipairs(face.variation_axes) do axes[i] = { entries.create_text_entry("Tag", one.axis_tag), entries.create_text_entry("Name", one.axis_name), number("Minimum", one.min_axis_value), number("Default", one.default_axis_value), number("Maximum", one.max_axis_value) } end
	for i, one in ipairs(face.named_instances) do
		local own = { entries.create_text_entry("Name", one.instance_name) } --: is(own, List(Entry))
		for _, axis in ipairs(face.variation_axes) do own[#own + 1] = number(axis.axis_tag, one.value_by_axis_tag[axis.axis_tag] or axis.default_axis_value) end
		styles[i] = own
	end
	local labels = {} --: is(labels, Map(String, String))
	for _, one in ipairs(features_of.list_selectable_features(face.font_features)) do labels[one.selectable_feature_tag] = one.feature_label end
	for i, one in ipairs(face.font_features) do features[i] = { entries.create_text_entry("Tag", one.feature_tag), entries.create_text_entry("Name", labels[one.feature_tag] or one.feature_name) } end
	for i, one in ipairs(characters.list_block_sections(face.code_point_ranges, known.blocks)) do blocks[i] = { entries.create_text_entry("Block", one.section_block_name), number("Characters", one.character_count) } end
	local out = { entries.create_group_entry("Names", called), entries.create_group_entry("Measures", measures) } --: is(out, List(Entry))
	local function add(name, all)
		--: is(name, String); is(all, List(List(Entry)))
		--: returns()
		if #all > 0 then out[#out + 1] = rows(name, all) end
	end
	add("Axes", axes)
	add("Styles", styles)
	add("OpenType features", features)
	add("Unicode blocks", blocks)
	if #all_names > 1 then
		local list = {} --: is(list, List(Json))
		for i, one in ipairs(all_names) do list[i] = one end
		out[#out + 1] = entries.create_json_entry("Fonts in this collection", json.serialize({ discriminator = "list", items = list }))
	end
	return out
end

function M.create_font_metadata_reader(o)
	--: is(o, FontMetadataOptions)
	--: returns(ReadFontMetadata)
	local function read(at, told)
		--: is(at, String); is(told, Function({ Optional(List(Entry)), Optional(String) }, {}))
		local path = o.path_from_address(at)
		if not path then return told(nil, "it isn't a file on this computer") end
		o.reader.open_font_file(path, function(font, why)
			if not font then return told(nil, why) end
			local own = font
			own.select_face(1, function(face, trouble)
				if not face then
					own.close_font()
					return told(nil, trouble)
				end
				local function tell(all)
					--: is(all, List(String))
					--: returns()
					own.close_font()
					told(M.list_metadata_sections(face, all, o.get_character_names()), nil)
				end
				if own.face_count > 1 then own.read_face_names(tell) else tell({}) end
			end)
		end)
	end
	--: is(read, ReadFontMetadata)
	return read
end

return M
