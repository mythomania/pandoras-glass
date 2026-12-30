-- Reads GObject Introspection annotations from the comments of C libraries that use them:
--
--   /**
--    * hb_shape:
--    * @features: (array length=num_features) (nullable): the features to apply
--    * Return value: (transfer full): an object that the caller must free
--
-- comments.name(comment) -> the function that it documents, or nil. comment: the text between "/**" and "*/"
-- comments.read(comment, params, lists) -> claims as text. params: the names of its parameters. lists: which of them, or
--   "result", have the type `char **`
--
-- Only annotations in parentheses are read, never the prose. A parameter without annotations stays unknown.
-- https://gi.readthedocs.io/en/latest/annotations/giannotations.html
--
local comments = {}

-- The annotations at the start of a text: { ["array"] = "length=n", ["out"] = "" }
local function notes(text)
	--: is(text, String)
	--: returns(Map(String, String))
	local found = {}
	--: is(found, Map(String, String))
	local at = 1
	while true do
		local inside, stop = text:match("^%s*%(([^()]*)%)[:%s]*()", at)
		if not inside or not stop then
			break
		end
		local word, rest = inside:match("^([%w%-]+)%s*(.*)$")
		found[word or ""] = rest or ""
		at = tonumber(stop) or #text + 1
	end
	return found
end

function comments.name(comment)
	--: is(comment, String)
	--: returns(Optional(String))
	return (comment:match("^[%s*]*([%a_][%w_]*):"))
end

function comments.read(comment, params, lists)
	--: is(comment, String); is(params, List(String)); is(lists, Map(String, Boolean))
	--: returns(List(String))
	local list = {}
	--: is(list, List(String))
	local known = {}
	--: is(known, Map(String, Boolean))
	for _, name in ipairs(params) do
		known[name] = true
	end
	-- An indented line continues the previous one.
	local text = comment:gsub("\n[ \t]*%*[ \t][ \t]+", " ") .. "\n"
	local places = {}
	--: is(places, Map(String, Map(String, String)))
	for name, rest in text:gmatch("\n[ \t]*%*[ \t]*@([%w_]+):([^\n]*)") do
		if known[name] then
			places[name] = notes(rest or "")
		end
	end
	local returned = text:match("\n[ \t]*%*[ \t]*Returns?[ %a]*:([^\n]*)")
	local result = notes(returned or "")
	-- Lengths that are out parameters themselves.
	local function is_place(name)
		local own = places[name]
		return own and (own["out"] or own["inout"]) ~= nil or false
	end
	for _, name in ipairs(params) do
		local own = places[name] or {}
		--: is(own, Map(String, String))
		local array = own["array"]
		local length = array and array:match("length=([%w_]+)")
		local size = array and array:match("fixed%-size=(%d+)")
		local out, both = own["out"], own["inout"]
		if length and known[length] then
			list[#list + 1] = (is_place(length) and "is_length_at(" or "is_length_of(") .. length .. ", " .. name .. ")"
		elseif size then
			list[#list + 1] = "has_length(" .. name .. ", " .. size .. ")"
		elseif array == "zero-terminated=1" and lists[name] then
			list[#list + 1] = "is_list_of_strings(" .. name .. ")"
		elseif (out or both) and not array then
			list[#list + 1] = "is_one(" .. name .. ")"
		end
		if out then
			list[#list + 1] = "only_writes(" .. name .. ")"
		elseif both then
			list[#list + 1] = "reads_and_writes(" .. name .. ")"
		end
		if own["nullable"] or own["optional"] then
			list[#list + 1] = "may_be_null(" .. name .. ")"
		end
		local closure = own["closure"]
		if closure and known[closure] then
			list[#list + 1] = "is_data_for(" .. closure .. ", " .. name .. ")"
		end
		if own["scope"] == "call" then
			list[#list + 1] = "is_called_during(" .. name .. ")"
		end
	end
	local length = (result["array"] or ""):match("length=([%w_]+)")
	if length and known[length] then
		list[#list + 1] = "is_length_at(" .. length .. ", result)"
	end
	if result["array"] == "zero-terminated=1" and lists["result"] then
		list[#list + 1] = "is_list_of_strings(result)"
	end
	if result["nullable"] then
		list[#list + 1] = "is_failure(NULL)"
	end
	if result["transfer"] == "full" then
		-- The function that ends it must come from a claim about the type.
		list[#list + 1] = "is_released_by(result, ?)"
	end
	return list
end

return comments
