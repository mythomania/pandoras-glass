-- From lua/media/formulas.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local formulas = require("media.formulas")
local results = require("results")
local watching = require("watching")
local values = require("media.values")
local values_watched = require("media.values_watched")

--: Watcher = {  }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(values_watched.Watcher)
	return {  }
end
local function kind_values_Moving(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(values.Moving, values.Moving))
	return values_watched.kinds.Moving(values_watcher(watcher))
end

function kinds.Channel(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Channel, formulas.Channel))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Channel(value)
	--: is(value, formulas.Channel)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.ColorOf(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.ColorOf, formulas.ColorOf))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ColorOf(value)
	--: is(value, formulas.ColorOf)
	--: returns(String)
	return watching.fields("ColorOf", watching.field("picture", watching.number_text(value.picture)) .. watching.field("channel", texts.Channel(value.channel)))
end

function kinds.Across(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Across, formulas.Across))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Across(_)
	--: is(_, formulas.Across)
	--: returns(String)
	return "Across"
end

function kinds.Down(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Down, formulas.Down))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Down(_)
	--: is(_, formulas.Down)
	--: returns(String)
	return "Down"
end

function kinds.Seconds(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Seconds, formulas.Seconds))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Seconds(_)
	--: is(_, formulas.Seconds)
	--: returns(String)
	return "Seconds"
end

function kinds.Sum(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Sum, formulas.Sum))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Sum(value)
	--: is(value, formulas.Sum)
	--: returns(String)
	return watching.fields("Sum", watching.field("of", watching.list_text(texts.Formula)(value.of)))
end

function kinds.Product(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Product, formulas.Product))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Product(value)
	--: is(value, formulas.Product)
	--: returns(String)
	return watching.fields("Product", watching.field("of", watching.list_text(texts.Formula)(value.of)))
end

function kinds.Least(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Least, formulas.Least))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Least(value)
	--: is(value, formulas.Least)
	--: returns(String)
	return watching.fields("Least", watching.field("of", watching.list_text(texts.Formula)(value.of)))
end

function kinds.Greatest(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Greatest, formulas.Greatest))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Greatest(value)
	--: is(value, formulas.Greatest)
	--: returns(String)
	return watching.fields("Greatest", watching.field("of", watching.list_text(texts.Formula)(value.of)))
end

function kinds.Difference(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Difference, formulas.Difference))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Difference(value)
	--: is(value, formulas.Difference)
	--: returns(String)
	return watching.fields("Difference", watching.field("a", texts.Formula(value.a)) .. watching.field("b", texts.Formula(value.b)))
end

function kinds.Quotient(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Quotient, formulas.Quotient))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Quotient(value)
	--: is(value, formulas.Quotient)
	--: returns(String)
	return watching.fields("Quotient", watching.field("a", texts.Formula(value.a)) .. watching.field("b", texts.Formula(value.b)))
end

function kinds.Power(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Power, formulas.Power))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Power(value)
	--: is(value, formulas.Power)
	--: returns(String)
	return watching.fields("Power", watching.field("base", texts.Formula(value.base)) .. watching.field("exponent", texts.Formula(value.exponent)))
end

function kinds.Sine(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Sine, formulas.Sine))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Sine(value)
	--: is(value, formulas.Sine)
	--: returns(String)
	return watching.fields("Sine", watching.field("of_radians", texts.Formula(value.of_radians)))
end

function kinds.IfLess(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.IfLess, formulas.IfLess))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.IfLess(value)
	--: is(value, formulas.IfLess)
	--: returns(String)
	return watching.fields("IfLess", watching.field("a", texts.Formula(value.a)) .. watching.field("b", texts.Formula(value.b)) .. watching.field("then_", texts.Formula(value.then_)) .. watching.field("otherwise", texts.Formula(value.otherwise)))
end

function kinds.Formula(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(formulas.Formula, formulas.Formula))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Formula(value)
	--: is(value, formulas.Formula)
	--: returns(String)
		if type(value) == "number" then return watching.number_text(value)
		elseif value.discriminator == "moving" then return values_watched.texts.Moving(value)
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

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
