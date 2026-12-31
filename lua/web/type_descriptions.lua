-- Describes the types of an interface as data: its records, and the parameters and results of its functions. A generic UI uses the
-- descriptions to show the JSON of web.codec and to ask for arguments. lua/web/codecs_from_annotations/write_codecs.lua generates them,
-- such as lua/folders/folder_types.lua.
local codec = require("web.codec")

local M = {}

-- sensitivity: Whether the text is marked results.Content or results.Confidential.
--: TextType = { discriminator = "text", sensitivity = codec.Sensitivity }
-- Always this text.
--: TextLiteralType = { discriminator = "just", text = String }
--: NumberType = { discriminator = "number" }
--: BooleanType = { discriminator = "yes or no" }
--: NoValueType = { discriminator = "nothing" }
--: DataLossType = { discriminator = "loss" }
--: CredentialsType = { discriminator = "login" }
--: OptionalType = { discriminator = "optional", value_type = TypeExpression }
--: ListType = { discriminator = "list", element_type = TypeExpression }
-- A page of a longer list.
--: ListPageType = { discriminator = "part", element_type = TypeExpression }
--: WithDataLossesType = { discriminator = "with losses", value_type = TypeExpression }
-- name: A key of TypeDescriptions.
--: TypeReference = { discriminator = "type", name = String }
--: TypeExpression = OneOf(TextType, TextLiteralType, NumberType, BooleanType, NoValueType, DataLossType, CredentialsType, OptionalType, ListType, ListPageType, WithDataLossesType, TypeReference)
--: RecordField = { name = String, data_type = TypeExpression }
-- "called": Returns one result. "listed": Returns pages of a list. "followed": Reports events.
--: ResponseType = OneOf("called", "listed", "followed")
-- is_optional: Some objects don't have the function. The object's `can` in the JSON says which ones it has.
-- side_effects, can_destroy_data: As in web.codec.
--: FunctionDescription = { name = String, side_effects = codec.SideEffects, can_destroy_data = Boolean, response_type = ResponseType, parameter_type = Optional(TypeExpression), result_type = TypeExpression, is_optional = Boolean }
-- fields: In the order of the annotation.
-- key: The field marked results.Key.
-- extended_type_names: The types that this type extends.
-- A record with functions is an object with an address.
--: RecordType = { discriminator = "record", fields = List(RecordField), functions = List(FunctionDescription), key_field_name = Optional(String), extended_type_names = List(String) }
--: ChoiceType = { discriminator = "choice", allowed_values = List(String) }
-- One of several record types, which the text in discriminator_field distinguishes.
--: UnionType = { discriminator = "cases", discriminator_field = String, case_names = List(String) }
--: TypeDescription = OneOf(RecordType, ChoiceType, UnionType)
-- By full name, such as "folders.folder.Folder". Includes the types of other interfaces that the interface uses.
--: TypeDescriptions = Map(String, TypeDescription)

-- Merges descriptions of several interfaces. own_types takes precedence.
function M.merge(own_types, other_type_lists)
	--: is(own_types, TypeDescriptions)
	--: is(other_type_lists, List(TypeDescriptions))
	--: returns(TypeDescriptions)
	local merged_types = {} --: is(merged_types, TypeDescriptions)
	for _, types in ipairs(other_type_lists) do for name, type_description in pairs(types) do merged_types[name] = type_description end end
	for name, type_description in pairs(own_types) do merged_types[name] = type_description end
	return merged_types
end

-- Returns whether an object of the type can be passed where expected_type_name is expected.
function M.is_assignable(types, type_name, expected_type_name)
	--: is(types, TypeDescriptions)
	--: is(type_name, String)
	--: is(expected_type_name, String)
	--: returns(Boolean)
	if type_name == expected_type_name then return true end
	local expected_type, actual_type = types[expected_type_name], types[type_name]
	if expected_type and expected_type.discriminator == "cases" then
		for _, case_name in ipairs(expected_type.case_names) do if M.is_assignable(types, type_name, case_name) then return true end end
		return false
	elseif actual_type and actual_type.discriminator == "record" then
		for _, extended_type_name in ipairs(actual_type.extended_type_names) do if M.is_assignable(types, extended_type_name, expected_type_name) then return true end end
		return false
	else return false end
end

return M
