-- From lua/money/amount.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local amount = require("money.amount")
local results = require("results")
local call_observer = require("call_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.

function kinds.Amount(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(amount.Amount, amount.Amount))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Amount(value)
	--: is(value, amount.Amount)
	--: returns(String)
	return call_observer.format_record("Amount", call_observer.format_field("currency", call_observer.quote_text(value.currency)) .. call_observer.format_field("units", call_observer.text_from_number(value.units)) .. call_observer.format_field("digits", call_observer.text_from_number(value.digits)))
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
