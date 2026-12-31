-- What a font file says of itself, for the view of metadata (pdog.viewers.metadata).
--
--   metadata.new({ reader, path_of, names }) -> read(at, told): told(sections), as image.metadata.entries has them, or told(nil, why). at: of a file; it's about its first font, and lists the names of the others. path_of, names: as of pdog.opening_fonts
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
--: ReadFontMetadata = Function({ String, Function({ Optional(List(Entry)), Optional(String) }, {}) }, {})
--: Options = { reader = readings.FontReader, path_from_address = Function({ String }, { Optional(String) }), names = Function({}, { names.CharacterNames }) }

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

function M.sections(face, all_names, known)
	--: is(face, faces.Face); is(all_names, List(String)); is(known, names.CharacterNames)
	--: returns(List(Entry))
	local called, measures, axes, styles, features, blocks = {}, { number("Glyphs", face.glyphs), number("Characters", face.characters), number("Units per em", face.units), number("Ascender", face.ascender), number("Descender", face.descender) }, {}, {}, {}, {}
	--: is(called, List(Entry)); is(measures, List(Entry)); is(axes, List(List(Entry))); is(styles, List(List(Entry))); is(features, List(List(Entry))); is(blocks, List(List(Entry)))
	for _, one in ipairs({ { "Family", face.family }, { "Style", face.style }, { "Version", face.version }, { "Manufacturer", face.manufacturer }, { "Designer", face.designer }, { "Description", face.description }, { "Copyright", face.copyright },
		{ "License", face.license }, { "License URL", face.license_url } }) do entries.add_text(called, one[1], one[2]) end
	for i, one in ipairs(face.axes) do axes[i] = { entries.create_text_entry("Tag", one.tag), entries.create_text_entry("Name", one.name), number("Minimum", one.min), number("Default", one.default), number("Maximum", one.max) } end
	for i, one in ipairs(face.styles) do
		local own = { entries.create_text_entry("Name", one.name) } --: is(own, List(Entry))
		for _, axis in ipairs(face.axes) do own[#own + 1] = number(axis.tag, one.axes[axis.tag] or axis.default) end
		styles[i] = own
	end
	local labels = {} --: is(labels, Map(String, String))
	for _, one in ipairs(features_of.list_selectable_features(face.features)) do labels[one.tag] = one.label end
	for i, one in ipairs(face.features) do features[i] = { entries.create_text_entry("Tag", one.tag), entries.create_text_entry("Name", labels[one.tag] or one.name) } end
	for i, one in ipairs(characters.sections(face.ranges, known.blocks)) do blocks[i] = { entries.create_text_entry("Block", one.name), number("Characters", one.count) } end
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

function M.new(o)
	--: is(o, Options)
	--: returns(ReadFontMetadata)
	local function read(at, told)
		--: is(at, String); is(told, Function({ Optional(List(Entry)), Optional(String) }, {}))
		local path = o.path_from_address(at)
		if not path then return told(nil, "it isn't a file on this computer") end
		o.reader.open(path, function(font, why)
			if not font then return told(nil, why) end
			local own = font
			own.face(1, function(face, trouble)
				if not face then
					own.close()
					return told(nil, trouble)
				end
				local function tell(all)
					--: is(all, List(String))
					--: returns()
					own.close()
					told(M.sections(face, all, o.names()), nil)
				end
				if own.faces > 1 then own.names(tell) else tell({}) end
			end)
		end)
	end
	--: is(read, ReadFontMetadata)
	return read
end

return M
