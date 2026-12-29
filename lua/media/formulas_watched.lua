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
	return {  }
end
--: is_function(values_watcher, { Watcher }, { values_watched.Watcher })
local function kind_values_Moving(watcher)
	--: is(watcher, Watcher)
	return values_watched.kinds.Moving(values_watcher(watcher))
end

function kinds.Channel(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Channel, { Watcher }, { watching.Kind(formulas.Channel, formulas.Channel) })
function texts.Channel(value)
	--: is(value, formulas.Channel)
	return watching.quoted(value)
end

function kinds.ColorOf(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ColorOf, { Watcher }, { watching.Kind(formulas.ColorOf, formulas.ColorOf) })
function texts.ColorOf(value)
	--: is(value, formulas.ColorOf)
	return watching.fields("ColorOf", watching.field("picture", watching.number_text(value.picture)) .. watching.field("channel", texts.Channel(value.channel)))
end

function kinds.Across(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Across, { Watcher }, { watching.Kind(formulas.Across, formulas.Across) })
function texts.Across(_)
	--: is(_, formulas.Across)
	return "Across"
end

function kinds.Down(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Down, { Watcher }, { watching.Kind(formulas.Down, formulas.Down) })
function texts.Down(_)
	--: is(_, formulas.Down)
	return "Down"
end

function kinds.Seconds(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Seconds, { Watcher }, { watching.Kind(formulas.Seconds, formulas.Seconds) })
function texts.Seconds(_)
	--: is(_, formulas.Seconds)
	return "Seconds"
end

function kinds.Sum(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Sum, { Watcher }, { watching.Kind(formulas.Sum, formulas.Sum) })
function texts.Sum(value)
	--: is(value, formulas.Sum)
	return watching.fields("Sum", watching.field("of", watching.list_text(texts.Formula)(value.of)))
end

function kinds.Product(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Product, { Watcher }, { watching.Kind(formulas.Product, formulas.Product) })
function texts.Product(value)
	--: is(value, formulas.Product)
	return watching.fields("Product", watching.field("of", watching.list_text(texts.Formula)(value.of)))
end

function kinds.Least(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Least, { Watcher }, { watching.Kind(formulas.Least, formulas.Least) })
function texts.Least(value)
	--: is(value, formulas.Least)
	return watching.fields("Least", watching.field("of", watching.list_text(texts.Formula)(value.of)))
end

function kinds.Greatest(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Greatest, { Watcher }, { watching.Kind(formulas.Greatest, formulas.Greatest) })
function texts.Greatest(value)
	--: is(value, formulas.Greatest)
	return watching.fields("Greatest", watching.field("of", watching.list_text(texts.Formula)(value.of)))
end

function kinds.Difference(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Difference, { Watcher }, { watching.Kind(formulas.Difference, formulas.Difference) })
function texts.Difference(value)
	--: is(value, formulas.Difference)
	return watching.fields("Difference", watching.field("a", texts.Formula(value.a)) .. watching.field("b", texts.Formula(value.b)))
end

function kinds.Quotient(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Quotient, { Watcher }, { watching.Kind(formulas.Quotient, formulas.Quotient) })
function texts.Quotient(value)
	--: is(value, formulas.Quotient)
	return watching.fields("Quotient", watching.field("a", texts.Formula(value.a)) .. watching.field("b", texts.Formula(value.b)))
end

function kinds.Power(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Power, { Watcher }, { watching.Kind(formulas.Power, formulas.Power) })
function texts.Power(value)
	--: is(value, formulas.Power)
	return watching.fields("Power", watching.field("base", texts.Formula(value.base)) .. watching.field("exponent", texts.Formula(value.exponent)))
end

function kinds.Sine(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Sine, { Watcher }, { watching.Kind(formulas.Sine, formulas.Sine) })
function texts.Sine(value)
	--: is(value, formulas.Sine)
	return watching.fields("Sine", watching.field("of_radians", texts.Formula(value.of_radians)))
end

function kinds.IfLess(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.IfLess, { Watcher }, { watching.Kind(formulas.IfLess, formulas.IfLess) })
function texts.IfLess(value)
	--: is(value, formulas.IfLess)
	return watching.fields("IfLess", watching.field("a", texts.Formula(value.a)) .. watching.field("b", texts.Formula(value.b)) .. watching.field("then_", texts.Formula(value.then_)) .. watching.field("otherwise", texts.Formula(value.otherwise)))
end

function kinds.Formula(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Formula, { Watcher }, { watching.Kind(formulas.Formula, formulas.Formula) })
function texts.Formula(value)
	--: is(value, formulas.Formula)
		if type(value) == "number" then return watching.number_text(value)
		elseif value.is == "moving" then return values_watched.texts.Moving(value)
		elseif value.is == "color of" then return texts.ColorOf(value)
		elseif value.is == "x px" then return texts.Across(value)
		elseif value.is == "y px" then return texts.Down(value)
		elseif value.is == "seconds" then return texts.Seconds(value)
		elseif value.is == "sum" then return texts.Sum(value)
		elseif value.is == "product" then return texts.Product(value)
		elseif value.is == "least" then return texts.Least(value)
		elseif value.is == "greatest" then return texts.Greatest(value)
		elseif value.is == "difference" then return texts.Difference(value)
		elseif value.is == "quotient" then return texts.Quotient(value)
		elseif value.is == "power" then return texts.Power(value)
		elseif value.is == "sine" then return texts.Sine(value)
		else return texts.IfLess(value) end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
