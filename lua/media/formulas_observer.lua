-- From lua/media/formulas.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local formulas = require("media.formulas")
local results = require("results")
local call_observer = require("call_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.

local function animated_values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(animated_values_observer.Watcher)
	return {  }
end
local function kind_animated_values_Moving(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.Moving, animated_values.Moving))
	return animated_values_observer.kinds.Moving(animated_values_watcher(watcher))
end

function kinds.Channel(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Channel, formulas.Channel))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Channel(value)
	--: is(value, formulas.Channel)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.ColorOf(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.ColorOf, formulas.ColorOf))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ColorOf(value)
	--: is(value, formulas.ColorOf)
	--: returns(String)
	return call_observer.format_record("ColorOf", call_observer.format_field("picture", call_observer.text_from_number(value.picture)) .. call_observer.format_field("channel", texts.Channel(value.channel)))
end

function kinds.Across(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Across, formulas.Across))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Across(_)
	--: is(_, formulas.Across)
	--: returns(String)
	return "Across"
end

function kinds.Down(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Down, formulas.Down))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Down(_)
	--: is(_, formulas.Down)
	--: returns(String)
	return "Down"
end

function kinds.Seconds(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Seconds, formulas.Seconds))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Seconds(_)
	--: is(_, formulas.Seconds)
	--: returns(String)
	return "Seconds"
end

function kinds.Sum(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Sum, formulas.Sum))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Sum(value)
	--: is(value, formulas.Sum)
	--: returns(String)
	return call_observer.format_record("Sum", call_observer.format_field("of", call_observer.create_list_formatter(texts.Formula)(value.of)))
end

function kinds.Product(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Product, formulas.Product))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Product(value)
	--: is(value, formulas.Product)
	--: returns(String)
	return call_observer.format_record("Product", call_observer.format_field("of", call_observer.create_list_formatter(texts.Formula)(value.of)))
end

function kinds.Least(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Least, formulas.Least))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Least(value)
	--: is(value, formulas.Least)
	--: returns(String)
	return call_observer.format_record("Least", call_observer.format_field("of", call_observer.create_list_formatter(texts.Formula)(value.of)))
end

function kinds.Greatest(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Greatest, formulas.Greatest))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Greatest(value)
	--: is(value, formulas.Greatest)
	--: returns(String)
	return call_observer.format_record("Greatest", call_observer.format_field("of", call_observer.create_list_formatter(texts.Formula)(value.of)))
end

function kinds.Difference(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Difference, formulas.Difference))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Difference(value)
	--: is(value, formulas.Difference)
	--: returns(String)
	return call_observer.format_record("Difference", call_observer.format_field("a", texts.Formula(value.a)) .. call_observer.format_field("b", texts.Formula(value.b)))
end

function kinds.Quotient(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Quotient, formulas.Quotient))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Quotient(value)
	--: is(value, formulas.Quotient)
	--: returns(String)
	return call_observer.format_record("Quotient", call_observer.format_field("a", texts.Formula(value.a)) .. call_observer.format_field("b", texts.Formula(value.b)))
end

function kinds.Power(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Power, formulas.Power))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Power(value)
	--: is(value, formulas.Power)
	--: returns(String)
	return call_observer.format_record("Power", call_observer.format_field("base", texts.Formula(value.base)) .. call_observer.format_field("exponent", texts.Formula(value.exponent)))
end

function kinds.Sine(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Sine, formulas.Sine))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Sine(value)
	--: is(value, formulas.Sine)
	--: returns(String)
	return call_observer.format_record("Sine", call_observer.format_field("of_radians", texts.Formula(value.of_radians)))
end

function kinds.IfLess(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.IfLess, formulas.IfLess))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.IfLess(value)
	--: is(value, formulas.IfLess)
	--: returns(String)
	return call_observer.format_record("IfLess", call_observer.format_field("a", texts.Formula(value.a)) .. call_observer.format_field("b", texts.Formula(value.b)) .. call_observer.format_field("then_", texts.Formula(value.then_)) .. call_observer.format_field("otherwise", texts.Formula(value.otherwise)))
end

function kinds.Formula(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Formula, formulas.Formula))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Formula(value)
	--: is(value, formulas.Formula)
	--: returns(String)
		if type(value) == "number" then return call_observer.text_from_number(value)
		elseif value.discriminator == "moving" then return animated_values_observer.texts.Moving(value)
		elseif value.discriminator == "color of" then return texts.ColorOf(value)
		elseif value.discriminator == "x px" then return texts.Across(value)
		elseif value.discriminator == "y px" then return texts.Down(value)
		elseif value.discriminator == "seconds" then return texts.Seconds(value)
		elseif value.discriminator == "sum" then return texts.Sum(value)
		elseif value.discriminator == "product" then return texts.Product(value)
		elseif value.discriminator == "least" then return texts.Least(value)
		elseif value.discriminator == "greatest" then return texts.Greatest(value)
		elseif value.discriminator == "difference" then return texts.Difference(value)
		elseif value.discriminator == "quotient" then return texts.Quotient(value)
		elseif value.discriminator == "power" then return texts.Power(value)
		elseif value.discriminator == "sine" then return texts.Sine(value)
		else return texts.IfLess(value) end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
