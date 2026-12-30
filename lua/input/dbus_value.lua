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

--: Num = { discriminator = "number", number = Number }
--: Text = { discriminator = "text", text = String }
--: Flag = { discriminator = "flag", flag = Boolean }
--: Items = { discriminator = "items", items = List(Value) }
--: Variant = { discriminator = "variant", signature = String, value = Value }
--: Value = OneOf(Num, Text, Flag, Items, Variant)

function M.number(n)
	--: is(n, Number)
	--: returns(Num)
	return { discriminator = "number", number = n }
end

function M.text(s)
	--: is(s, String)
	--: returns(Text)
	return { discriminator = "text", text = s }
end

function M.flag(b)
	--: is(b, Boolean)
	--: returns(Flag)
	return { discriminator = "flag", flag = b }
end

function M.items(list)
	--: is(list, List(Value))
	--: returns(Items)
	return { discriminator = "items", items = list }
end

function M.variant(signature, v)
	--: is(signature, String); is(v, Value)
	--: returns(Variant)
	return { discriminator = "variant", signature = signature, value = v }
end

function M.as_number(v)
	--: is(v, Optional(Value))
	--: returns(Optional(Number))
	return v and v.discriminator == "number" and v.number or nil
end

function M.as_text(v)
	--: is(v, Optional(Value))
	--: returns(Optional(String))
	return v and v.discriminator == "text" and v.text or nil
end

function M.as_flag(v)
	--: is(v, Optional(Value))
	--: returns(Optional(Boolean))
	if v and v.discriminator == "flag" then return v.flag end
	return nil
end

function M.as_items(v)
	--: is(v, Optional(Value))
	--: returns(Optional(List(Value)))
	return v and v.discriminator == "items" and v.items or nil
end

function M.as_variant(v)
	--: is(v, Optional(Value))
	--: returns(Optional(Value))
	return v and v.discriminator == "variant" and v.value or nil
end

return M
