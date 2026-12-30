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
local carried = require("web.codec")

local M = {}

--: Text = { discriminator = "text", sensitivity = carried.Sensitivity }
--: Just = { discriminator = "just", text = String }
--: Number_ = { discriminator = "number" }
--: Boolean_ = { discriminator = "yes or no" }
--: Nothing = { discriminator = "nothing" }
--: Loss = { discriminator = "loss" }
--: Login = { discriminator = "login" }
--: Optional_ = { discriminator = "optional", value_type = TypeExpression }
--: List_ = { discriminator = "list", element_type = TypeExpression }
--: Part = { discriminator = "part", element_type = TypeExpression }
--: WithLosses = { discriminator = "with losses", value_type = TypeExpression }
--: Named = { discriminator = "type", name = String }
--: TypeExpression = OneOf(Text, Just, Number_, Boolean_, Nothing, Loss, Login, Optional_, List_, Part, WithLosses, Named)
--: Field = { name = String, data_type = TypeExpression }
--: Way = OneOf("called", "listed", "followed")
--: Can = { name = String, side_effects = carried.Does, destroys = Boolean, response_type = Way, parameter_type = Optional(TypeExpression), result_type = TypeExpression, is_optional = Boolean }
--: Record = { discriminator = "record", fields = List(Field), functions = List(Can), key = Optional(String), counts_as = List(String) }
--: Choice = { discriminator = "choice", allowed_values = List(String) }
--: Cases = { discriminator = "cases", field = String, case_names = List(String) }
--: Type = OneOf(Record, Choice, Cases)
--: Types = Map(String, Type)

function M.merge(own, others)
	--: is(own, Types)
	--: is(others, List(Types))
	--: returns(Types)
	local all = {} --: is(all, Types)
	for _, one in ipairs(others) do for name, type_ in pairs(one) do all[name] = type_ end end
	for name, type_ in pairs(own) do all[name] = type_ end
	return all
end

function M.fits(types, name, wanted)
	--: is(types, Types)
	--: is(name, String)
	--: is(wanted, String)
	--: returns(Boolean)
	if name == wanted then return true end
	local wants, own = types[wanted], types[name]
	if wants and wants.discriminator == "cases" then
		for _, one in ipairs(wants.case_names) do if M.fits(types, name, one) then return true end end
		return false
	elseif own and own.discriminator == "record" then
		for _, one in ipairs(own.counts_as) do if M.fits(types, one, wanted) then return true end end
		return false
	else return false end
end

return M
