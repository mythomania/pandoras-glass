-- A tensor as a file of weights describes it, without its data, and how tensors are written for people.
--
--   Tensor: type: as the format names it ("F16", "Q4_K"). shape: as the file has it. parameters: how many values it has. size_bytes: of its data; nil: the type isn't known here
--   tensor.write_count(n) -> "7.24 B", "124 M", "5,120": a number of parameters, as model cards write it
--   tensor.write_bytes(n) -> "4.37 GB": a size in decimal units, as file managers show it
--   tensor.sum(tensors) -> Totals. types: the type names, the one with the most parameters first
--   tensor.write_rows(tensors) -> JSON: a list with a record for each, which a view of data shows as a table
local json = require("web.json")

local M = {}

--: Tensor = {
--:   name = String,
--:   type = String,
--:   shape = List(Number),
--:   parameters = Number,
--:   size_bytes = Optional(Number),
--: }
-- Reads a part of a file: need(at, count, give): give(the bytes from `at`, counted from 0; fewer or "" if they can't be read). It may give at once.
--: Need = Function({ Number, Number, Function({ String }, {}) }, {})
--: Totals = {
--:   parameters = Number,
--:   size_bytes = Number,
--:   types = List(String),
--: }

local UNITS = { "bytes", "kB", "MB", "GB", "TB", "PB" }

function M.write_bytes(n)
	--: is(n, Number)
	local unit = 1
	while n >= 1000 and unit < #UNITS do n, unit = n / 1000, unit + 1 end
	return (unit > 1 and n < 100 and ("%.2f"):format(n) or ("%.0f"):format(n)) .. " " .. (UNITS[unit] or "")
end
--: is_function(M.write_bytes, { Number }, { String })

function M.write_count(n)
	--: is(n, Number)
	for _, one in ipairs({ { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" } }) do
		local from, letter = one[1], one[2]
		if type(from) == "number" and type(letter) == "string" and n >= from then return (n / from < 100 and ("%.2f"):format(n / from) or ("%.0f"):format(n / from)) .. " " .. letter end
	end
	local digits = ("%.0f"):format(n)
	local grouped = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return grouped
end
--: is_function(M.write_count, { Number }, { String })

function M.sum(tensors)
	--: is(tensors, List(Tensor))
	local parameters, size, by_type, types = 0, 0, {}, {} --: is(by_type, Map(String, Number)); is(types, List(String))
	for _, one in ipairs(tensors) do
		parameters, size = parameters + one.parameters, size + (one.size_bytes or 0)
		if not by_type[one.type] then types[#types + 1] = one.type end
		by_type[one.type] = (by_type[one.type] or 0) + one.parameters
	end
	table.sort(types, function(a, b) return (by_type[a] or 0) > (by_type[b] or 0) end)
	return { parameters = parameters, size_bytes = size, types = types }
end
--: is_function(M.sum, { List(Tensor) }, { Totals })

function M.write_rows(tensors)
	--: is(tensors, List(Tensor))
	if #tensors == 0 then return "[]" end
	local out = {} --: is(out, List(String))
	for i, one in ipairs(tensors) do
		local shape = {} --: is(shape, List(String))
		for d, n in ipairs(one.shape) do shape[d] = ("%.0f"):format(n) end
		local size = one.size_bytes
		out[i] = ('    { "Name": %s, "Type": %s, "Shape": %s, "Parameters": %.0f, "Bytes": %s }'):format(json.text(one.name), json.text(one.type), json.text(table.concat(shape, " × ")), one.parameters, size and ("%.0f"):format(size) or "null")
	end
	return "[\n" .. table.concat(out, ",\n") .. "\n  ]"
end
--: is_function(M.write_rows, { List(Tensor) }, { String })

return M
