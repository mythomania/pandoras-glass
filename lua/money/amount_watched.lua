-- From lua/money/amount.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local amount = require("money.amount")
local results = require("results")
local watching = require("watching")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.Amount(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(amount.Amount, amount.Amount))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Amount(value)
	--: is(value, amount.Amount)
	--: returns(String)
	return watching.fields("Amount", watching.field("currency", watching.quoted(value.currency)) .. watching.field("units", watching.number_text(value.units)) .. watching.field("digits", watching.number_text(value.digits)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
