-- The types of an interface as data: what its values are made of, and what its functions take and give. tools/carried/write.lua writes them from the annotations, such as
-- lua/folders/folder_types.lua. web.carried's JSON says what is there; with this one knows how to show it, and what to ask for before something is called.
--
--   Types: by their whole name, such as "folders.folder.Folder", also those of other interfaces that they use
--   Type: Record: fields in the order of the annotation. key: the field by which one is told from others beside it (results.Key). counts_as: what it can be given for, too.
--       A Record with functions is a thing, which has an address
--     Choice: one of these texts. Cases: one of these Records, told apart by the text that each has in `field`
--   Kind: of a field, or of what a function takes or gives. "just": always this text. "type": a Type, by its name. "part": of a list that can be long. holds: as results.Content and
--     Password mark it
--   Can: a function. does, destroys: as in web.carried. way: "called" tells what it gives once, "listed" tells a part of a list, "followed" tells each that it hears. is_optional: some
--     don't have it; which do says `can` in the JSON
--
--   described.with(own, others) -> Types: these and those
--   described.fits(types, name, wanted): whether a thing of that type can be given for a wanted one
local carried = require("web.carried")

local M = {}

--: Text = { is = "text", holds = carried.Holds }
--: Just = { is = "just", text = String }
--: Number_ = { is = "number" }
--: Boolean_ = { is = "yes or no" }
--: Nothing = { is = "nothing" }
--: Loss = { is = "loss" }
--: Login = { is = "login" }
--: Optional_ = { is = "optional", of = Kind }
--: List_ = { is = "list", of = Kind }
--: Part = { is = "part", of = Kind }
--: WithLosses = { is = "with losses", of = Kind }
--: Named = { is = "type", name = String }
--: Kind = OneOf(Text, Just, Number_, Boolean_, Nothing, Loss, Login, Optional_, List_, Part, WithLosses, Named)
--: Field = { name = String, kind = Kind }
--: Way = OneOf("called", "listed", "followed")
--: Can = { name = String, does = carried.Does, destroys = Boolean, way = Way, takes = Optional(Kind), gives = Kind, is_optional = Boolean }
--: Record = { is = "record", fields = List(Field), functions = List(Can), key = Optional(String), counts_as = List(String) }
--: Choice = { is = "choice", of = List(String) }
--: Cases = { is = "cases", field = String, of = List(String) }
--: Type = OneOf(Record, Choice, Cases)
--: Types = Map(String, Type)

function M.with(own, others)
	--: is(own, Types)
	--: is(others, List(Types))
	local all = {} --: is(all, Types)
	for _, one in ipairs(others) do for name, type_ in pairs(one) do all[name] = type_ end end
	for name, type_ in pairs(own) do all[name] = type_ end
	return all
end
--: is_function(M.with, { Types, List(Types) }, { Types })

function M.fits(types, name, wanted)
	--: is(types, Types)
	--: is(name, String)
	--: is(wanted, String)
	if name == wanted then return true end
	local wants, own = types[wanted], types[name]
	if wants and wants.is == "cases" then
		for _, one in ipairs(wants.of) do if M.fits(types, name, one) then return true end end
		return false
	elseif own and own.is == "record" then
		for _, one in ipairs(own.counts_as) do if M.fits(types, one, wanted) then return true end end
		return false
	else return false end
end
--: is_function(M.fits, { Types, String, String }, { Boolean })

return M
