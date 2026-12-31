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
local function kind_animated_values_KeyframeAnimation(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(animated_values.KeyframeAnimation, animated_values.KeyframeAnimation))
	return animated_values_observer.kinds.KeyframeAnimation(animated_values_watcher(watcher))
end

function kinds.ColorChannel(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.ColorChannel, formulas.ColorChannel))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ColorChannel(value)
	--: is(value, formulas.ColorChannel)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.ChannelValue(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.ChannelValue, formulas.ChannelValue))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ChannelValue(value)
	--: is(value, formulas.ChannelValue)
	--: returns(String)
	return call_observer.format_record("ChannelValue", call_observer.format_field("input_number", call_observer.text_from_number(value.input_number)) .. call_observer.format_field("channel", texts.ColorChannel(value.channel)))
end

function kinds.PixelX(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.PixelX, formulas.PixelX))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PixelX(_)
	--: is(_, formulas.PixelX)
	--: returns(String)
	return "PixelX"
end

function kinds.PixelY(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.PixelY, formulas.PixelY))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PixelY(_)
	--: is(_, formulas.PixelY)
	--: returns(String)
	return "PixelY"
end

function kinds.CurrentTime(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.CurrentTime, formulas.CurrentTime))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.CurrentTime(_)
	--: is(_, formulas.CurrentTime)
	--: returns(String)
	return "CurrentTime"
end

function kinds.Sum(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Sum, formulas.Sum))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Sum(value)
	--: is(value, formulas.Sum)
	--: returns(String)
	return call_observer.format_record("Sum", call_observer.format_field("operands", call_observer.create_list_formatter(texts.Formula)(value.operands)))
end

function kinds.Product(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Product, formulas.Product))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Product(value)
	--: is(value, formulas.Product)
	--: returns(String)
	return call_observer.format_record("Product", call_observer.format_field("operands", call_observer.create_list_formatter(texts.Formula)(value.operands)))
end

function kinds.Minimum(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Minimum, formulas.Minimum))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Minimum(value)
	--: is(value, formulas.Minimum)
	--: returns(String)
	return call_observer.format_record("Minimum", call_observer.format_field("operands", call_observer.create_list_formatter(texts.Formula)(value.operands)))
end

function kinds.Maximum(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Maximum, formulas.Maximum))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Maximum(value)
	--: is(value, formulas.Maximum)
	--: returns(String)
	return call_observer.format_record("Maximum", call_observer.format_field("operands", call_observer.create_list_formatter(texts.Formula)(value.operands)))
end

function kinds.Subtraction(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Subtraction, formulas.Subtraction))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Subtraction(value)
	--: is(value, formulas.Subtraction)
	--: returns(String)
	return call_observer.format_record("Subtraction", call_observer.format_field("minuend", texts.Formula(value.minuend)) .. call_observer.format_field("subtrahend", texts.Formula(value.subtrahend)))
end

function kinds.Quotient(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.Quotient, formulas.Quotient))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Quotient(value)
	--: is(value, formulas.Quotient)
	--: returns(String)
	return call_observer.format_record("Quotient", call_observer.format_field("dividend", texts.Formula(value.dividend)) .. call_observer.format_field("divisor", texts.Formula(value.divisor)))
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
	return call_observer.format_record("Sine", call_observer.format_field("angle_radians", texts.Formula(value.angle_radians)))
end

function kinds.IfLess(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(formulas.IfLess, formulas.IfLess))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.IfLess(value)
	--: is(value, formulas.IfLess)
	--: returns(String)
	return call_observer.format_record("IfLess", call_observer.format_field("left", texts.Formula(value.left)) .. call_observer.format_field("right", texts.Formula(value.right)) .. call_observer.format_field("value_if_less", texts.Formula(value.value_if_less)) .. call_observer.format_field("value_otherwise", texts.Formula(value.value_otherwise)))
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
		elseif value.discriminator == "keyframes" then return animated_values_observer.texts.KeyframeAnimation(value)
		elseif value.discriminator == "channel" then return texts.ChannelValue(value)
		elseif value.discriminator == "x px" then return texts.PixelX(value)
		elseif value.discriminator == "y px" then return texts.PixelY(value)
		elseif value.discriminator == "seconds" then return texts.CurrentTime(value)
		elseif value.discriminator == "sum" then return texts.Sum(value)
		elseif value.discriminator == "product" then return texts.Product(value)
		elseif value.discriminator == "minimum" then return texts.Minimum(value)
		elseif value.discriminator == "maximum" then return texts.Maximum(value)
		elseif value.discriminator == "difference" then return texts.Subtraction(value)
		elseif value.discriminator == "quotient" then return texts.Quotient(value)
		elseif value.discriminator == "power" then return texts.Power(value)
		elseif value.discriminator == "sine" then return texts.Sine(value)
		else return texts.IfLess(value) end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
