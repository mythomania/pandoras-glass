-- From lua/money/amount.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local amount = require("money.amount")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

function kinds.Amount(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(amount.Amount, amount.Amount))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Amount(value)
	--: is(value, amount.Amount)
	--: returns(String)
	return call_observer.fields("Amount", call_observer.field("currency", call_observer.quoted(value.currency)) .. call_observer.field("units", call_observer.number_text(value.units)) .. call_observer.field("digits", call_observer.number_text(value.digits)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
