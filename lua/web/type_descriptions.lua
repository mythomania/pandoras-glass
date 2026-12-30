-- The types of an interface as data: its values, and what its functions take and return. lua/web/carried_from_annotations/write_codecs.lua generates them, such as lua/folders/folder_types.lua. A generic UI uses
-- them to show the JSON of web.codec and to ask for arguments.
--
--   Types: by full name, such as "folders.folder.Folder", including types of other interfaces that they use
--   Type: Record: fields in the order of the annotation. key: the field marked results.Key. counts_as: types that it extends. A Record with functions is an object with an address
--     Choice: one of these strings. Cases: one of these Records, distinguished by the string in `field`
--   Kind: the type of a field, argument or result. "just": always this string. "type": a Type, by name. "part": a part of a long list. holds: whether it's marked results.Content or Password
--   Can: a function. does, destroys: as in web.codec. way: "called" returns one result, "listed" returns parts of a list, "followed" reports events. is_optional: some objects lack
--     it; the object's `can` in the JSON says whether it's there
--
--   described.with(own, others) -> Types: merged; own takes precedence
--   described.fits(types, name, wanted): whether an object of this type can be passed where `wanted` is expected
local codec = require("web.codec")

local M = {}

--: TextType = { discriminator = "text", sensitivity = codec.Sensitivity }
--: LiteralType = { discriminator = "just", text = String }
--: NumberType = { discriminator = "number" }
--: BooleanType = { discriminator = "yes or no" }
--: NoValueType = { discriminator = "nothing" }
--: DataLossType = { discriminator = "loss" }
--: LoginType = { discriminator = "login" }
--: OptionalType = { discriminator = "optional", value_type = TypeExpression }
--: ListType = { discriminator = "list", element_type = TypeExpression }
--: ListPageType = { discriminator = "part", element_type = TypeExpression }
--: WithDataLossesType = { discriminator = "with losses", value_type = TypeExpression }
--: TypeReference = { discriminator = "type", name = String }
--: TypeExpression = OneOf(TextType, LiteralType, NumberType, BooleanType, NoValueType, DataLossType, LoginType, OptionalType, ListType, ListPageType, WithDataLossesType, TypeReference)
--: RecordField = { name = String, data_type = TypeExpression }
--: ResponseType = OneOf("called", "listed", "followed")
--: FunctionDescription = { name = String, side_effects = codec.SideEffects, can_destroy_data = Boolean, response_type = ResponseType, parameter_type = Optional(TypeExpression), result_type = TypeExpression, is_optional = Boolean }
--: RecordType = { discriminator = "record", fields = List(RecordField), functions = List(FunctionDescription), key = Optional(String), extended_type_names = List(String) }
--: ChoiceType = { discriminator = "choice", allowed_values = List(String) }
--: UnionType = { discriminator = "cases", discriminator_field = String, case_names = List(String) }
--: TypeDescription = OneOf(RecordType, ChoiceType, UnionType)
--: TypeDescriptions = Map(String, TypeDescription)

function M.merge(own_types, other_type_lists)
	--: is(own_types, TypeDescriptions)
	--: is(other_type_lists, List(TypeDescriptions))
	--: returns(TypeDescriptions)
	local merged_types = {} --: is(merged_types, TypeDescriptions)
	for _, types in ipairs(other_type_lists) do for name, type_description in pairs(types) do merged_types[name] = type_description end end
	for name, type_description in pairs(own_types) do merged_types[name] = type_description end
	return merged_types
end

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
