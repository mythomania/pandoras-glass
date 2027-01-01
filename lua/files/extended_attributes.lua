-- Converts between the extended attributes of a file and stored properties (files.text_properties). Tags and the comment have the form of
-- the Common Extended Attributes of freedesktop.org, so file managers and this app see each other's: "xdg.tags" is a list of tags with
-- commas between them, and "xdg.comment" is the text of the property "comment". Every other attribute is a property with the same name.
--
-- Attribute names don't have the prefix "user.", as in files.file_system.
local text_properties = require("files.text_properties")

local M = {}

M.TAGS_ATTRIBUTE_NAME, M.COMMENT_ATTRIBUTE_NAME = "xdg.tags", "xdg.comment"
local COMMENT_PROPERTY_NAME = "comment"

--: local StoredProperty = text_properties.StoredProperty
--: ExtendedAttributeChange = { attributes_to_set = List(StoredProperty), attribute_names_to_remove = List(String) }

-- Returns the tags, each once, and the same tags as a set.
local function parse_tags(text)
	--: is(text, String)
	--: returns(List(String), Set(String))
	local tags, has_tag = {}, {} --: is(tags, List(String)); is(has_tag, Set(String))
	for untrimmed_tag in text:gmatch("[^,]+") do
		local name = untrimmed_tag:match("^%s*(.-)%s*$") or ""
		if name ~= "" and not has_tag[name] then tags[#tags + 1], has_tag[name] = name, true end
	end
	return tags, has_tag
end

function M.stored_properties_from_extended_attributes(attributes)
	--: is(attributes, List(StoredProperty))
	--: returns(List(StoredProperty))
	local stored_properties = {} --: is(stored_properties, List(StoredProperty))
	for _, attribute in ipairs(attributes) do
		if attribute.name == M.TAGS_ATTRIBUTE_NAME then
			for _, name in ipairs((parse_tags(attribute.text))) do stored_properties[#stored_properties + 1] = { name = name, text = "" } end
		elseif attribute.name == M.COMMENT_ATTRIBUTE_NAME then
			if attribute.text ~= "" then stored_properties[#stored_properties + 1] = { name = COMMENT_PROPERTY_NAME, text = attribute.text } end
		else stored_properties[#stored_properties + 1] = { name = attribute.name, text = attribute.text } end
	end
	return stored_properties
end

-- attributes: The current attributes of the file. Returns nil and an error message if the change can't be stored.
function M.plan_extended_attribute_change(attributes, change)
	--: is(attributes, List(StoredProperty)); is(change, text_properties.StoredPropertyChange)
	--: returns(Optional(ExtendedAttributeChange), Optional(String))
	local tags, has_tag, has_attribute, old_tags_text = {}, {}, {}, nil
	--: is(tags, List(String)); is(has_tag, Set(String)); is(has_attribute, Set(String)); is(old_tags_text, Optional(String))
	for _, attribute in ipairs(attributes) do
		has_attribute[attribute.name] = true
		if attribute.name == M.TAGS_ATTRIBUTE_NAME then
			tags, has_tag = parse_tags(attribute.text)
			old_tags_text = attribute.text
		end
	end
	local attributes_to_set, attribute_names_to_remove, previous_tags_text = {}, {}, table.concat(tags, ",")
	--: is(attributes_to_set, List(StoredProperty)); is(attribute_names_to_remove, List(String))
	for _, stored_property in ipairs(change.properties_to_set) do
		if stored_property.name == M.TAGS_ATTRIBUTE_NAME or stored_property.name == M.COMMENT_ATTRIBUTE_NAME then return nil, "“" .. stored_property.name .. "” is where tags and the comment are kept: set a tag or “comment” instead" end
		if stored_property.text == "" then
			if stored_property.name:find(",", 1, true) then return nil, "a tag can't contain a comma there" end
			-- It's already stored as an attribute with an empty text.
			if not has_tag[stored_property.name] and not has_attribute[stored_property.name] then tags[#tags + 1], has_tag[stored_property.name] = stored_property.name, true end
		elseif stored_property.name == COMMENT_PROPERTY_NAME then attributes_to_set[#attributes_to_set + 1] = { name = M.COMMENT_ATTRIBUTE_NAME, text = stored_property.text }
		else attributes_to_set[#attributes_to_set + 1] = { name = stored_property.name, text = stored_property.text } end
	end
	for _, name in ipairs(change.names_to_remove) do
		if has_tag[name] then
			has_tag[name] = nil
			for i, tag in ipairs(tags) do
				if tag == name then
					table.remove(tags, i)
					break
				end
			end
		end
		if name == COMMENT_PROPERTY_NAME and has_attribute[M.COMMENT_ATTRIBUTE_NAME] then attribute_names_to_remove[#attribute_names_to_remove + 1] = M.COMMENT_ATTRIBUTE_NAME end
		if has_attribute[name] and name ~= M.TAGS_ATTRIBUTE_NAME and name ~= M.COMMENT_ATTRIBUTE_NAME then attribute_names_to_remove[#attribute_names_to_remove + 1] = name end
	end
	local new_tags_text = table.concat(tags, ",")
	if new_tags_text == "" then
		if old_tags_text then attribute_names_to_remove[#attribute_names_to_remove + 1] = M.TAGS_ATTRIBUTE_NAME end
	elseif new_tags_text ~= previous_tags_text then attributes_to_set[#attributes_to_set + 1] = { name = M.TAGS_ATTRIBUTE_NAME, text = new_tags_text } end
	return { attributes_to_set = attributes_to_set, attribute_names_to_remove = attribute_names_to_remove }, nil
end

return M
