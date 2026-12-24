-- Values in D-Bus messages. Only a signature that comes with them says what
-- they are, so each knows its kind.
--
--   number(n), text(s) (also object paths and signatures), flag(b),
--   items(list) (arrays, structs and dictionary entries) and
--   variant(signature, v) make one.
--   as_number(v), as_text(v), as_flag(v), as_items(v) and as_variant(v) (the
--   value inside) take one apart; nil when v is of another kind or nil: what
--   other programs send may be anything.
local M = {}

--: Num = { type = "number", number = Number }
--: Text = { type = "text", text = String }
--: Flag = { type = "flag", flag = Boolean }
--: Items = { type = "items", items = List(Value) }
--: Variant = { type = "variant", signature = String, value = Value }
--: Value = OneOf(Num, Text, Flag, Items, Variant)

function M.number(n) return { type = "number", number = n } end
--: is_function(M.number, { Number }, { Num })

function M.text(s) return { type = "text", text = s } end
--: is_function(M.text, { String }, { Text })

function M.flag(b) return { type = "flag", flag = b } end
--: is_function(M.flag, { Boolean }, { Flag })

function M.items(list) return { type = "items", items = list } end
--: is_function(M.items, { List(Value) }, { Items })

function M.variant(signature, v) return { type = "variant", signature = signature, value = v } end
--: is_function(M.variant, { String, Value }, { Variant })

function M.as_number(v)
	--: is(v, Optional(Value))
	return v and v.type == "number" and v.number or nil
end

function M.as_text(v)
	--: is(v, Optional(Value))
	return v and v.type == "text" and v.text or nil
end

function M.as_flag(v)
	--: is(v, Optional(Value))
	if v and v.type == "flag" then return v.flag end
	return nil
end

function M.as_items(v)
	--: is(v, Optional(Value))
	return v and v.type == "items" and v.items or nil
end

function M.as_variant(v)
	--: is(v, Optional(Value))
	return v and v.type == "variant" and v.value or nil
end

return M
