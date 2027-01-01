-- What a description (data.description) says of a file that data.language has read: the type of each entry, and what is wrong with it.
--
--   rules.new(language, description) -> Rules. Without a description, nothing is said
--     within(doc, inside, type) -> what is said of what is in one of that type, which can depend on what is in it; nil: nothing. In one with very many entries it isn't looked for
--     child(inside, within, name) -> what is said of an entry in one that is `within`: its type, and what it's for; nil: there can't be such a name
--     missing(doc, entry, type) -> what has to be in it and isn't, as people are told, or nil
--     said(doc, inside, within, entry) -> its type, what it's for, and what is wrong with it
--     top(): the type of the whole, or nil
--     mistakes(doc, pause) -> all that is wrong, in the text or by the description, in the order of the text. pause: as in data.language
--       Found: entry, type: what only the description finds has the entry, and its type unless there can't be such a name
local descriptions = require("data.description")
local language = require("data.language")
local types = require("net.service_types")

local M = {}

--: local Doc = language.Doc
--: local Entry = language.Entry
--: local Inside = language.ContainerContent
--: local Type = types.DataType
--: Found = { at = Number, why = String, entry = Optional(Entry), type = Optional(Type) }
--: Rules = { within = Function({ Doc, Inside, Optional(Type) }, { Optional(Type) }), child = Function({ Inside, Optional(Type), Optional(String) }, { Optional(Type), Optional(String) }), missing = Function({ Doc, Entry, Optional(Type) }, { Optional(String) }), said = Function({ Doc, Inside, Optional(Type), Entry }, { Optional(Type), Optional(String), Optional(String) }), top = Function({}, { Optional(Type) }), mistakes = Function({ Doc, Function({}, {}) }, { List(Found) }) }

-- Longer lists and records aren't looked through for what they are.
local MANY = 1000

function M.new(spoken, description)
	--: is(spoken, language.Language); is(description, Optional(descriptions.Description))
	--: returns(Rules)
	local names = description and description.names or {} --: is(names, types.NamedTypes)
	local function within_of(now, inside, type_)
		--: is(now, Doc); is(inside, Inside); is(type_, Optional(Type))
		--: returns(Optional(Type))
		if not type_ or inside.at == language.WHOLE then return type_ end
		local by_name = nil --: is(by_name, Optional(Map(String, Entry)))
		return descriptions.find_container_type(type_, names, inside.node_type, function(name)
			if inside.count > MANY then return nil end
			local all = by_name or {} --: is(all, Map(String, Entry))
			if not by_name then
				for _, one in ipairs(language.entries(inside)) do all[one.name or ""] = one end
				by_name = all
			end
			local one = all[name]
			if not one or language.holds_others(one) then return nil end
			return { kind = one.node_type, said = (spoken.typed_of(now, one)) }
		end)
	end
	local function child(inside, within, name)
		--: is(inside, Inside); is(within, Optional(Type)); is(name, Optional(String))
		--: returns(Optional(Type), Optional(String))
		if not within then return nil, nil end
		if inside.at == language.WHOLE then return descriptions.plain(within, names), nil end
		local own, about = descriptions.child(within, name)
		return own and descriptions.plain(own, names), about
	end
	local function missing(now, one, type_)
		--: is(now, Doc); is(one, Entry); is(type_, Optional(Type))
		--: returns(Optional(String))
		if one.node_type ~= "record" or one.count > MANY or not type_ then return nil end
		local inside = now.get_container_content(one.value_from, one.key)
		local within = within_of(now, inside, type_)
		if not within or within.discriminator ~= "record" then return nil end
		local there = {} --: is(there, Set(String))
		for _, each in ipairs(language.entries(inside)) do there[each.name or ""] = true end
		-- YAML's way to take over what another one has.
		if there["<<"] then return nil end
		local all = descriptions.missing(within, function(name) return there[name] == true end)
		return #all > 0 and "Missing: " .. table.concat(all, ", ") .. "." or nil
	end
	-- Its type, what it's for, and what only the description finds wrong with it.
	local function judged(now, inside, within, one)
		--: is(now, Doc); is(inside, Inside); is(within, Optional(Type)); is(one, Entry)
		--: returns(Optional(Type), Optional(String), Optional(String))
		local why, name = nil, one.name --: is(why, Optional(String))
		if not within or one.node_type == "comment" then return nil, nil, nil end
		local own_type, about = child(inside, within, name)
		-- "$schema" and YAML's "<<" are about the file itself.
		if name ~= "$schema" and name ~= "<<" then
			if not own_type then why = not one.error_message and "Unknown key." or nil
			elseif one.node_type ~= "mistake" and one.node_type ~= "same" then why = descriptions.wrong(own_type, one.node_type, language.holds_others(one) and "" or (spoken.typed_of(now, one))) or missing(now, one, own_type) end
		end
		return own_type, about, why
	end
	local function said(now, inside, within, one)
		--: is(now, Doc); is(inside, Inside); is(within, Optional(Type)); is(one, Entry)
		--: returns(Optional(Type), Optional(String), Optional(String))
		local own_type, about, why = judged(now, inside, within, one)
		return own_type, about, why and one.error_message and why .. " " .. one.error_message or why or one.error_message
	end
	-- What only the description finds wrong, in all that is in one.
	local function look(now, inside, given, out, pause)
		--: is(now, Doc); is(inside, Inside); is(given, Optional(Type)); is(out, List(Found)); is(pause, Function({}, {}))
		--: returns()
		local within = within_of(now, inside, given)
		if not within then return end
		for i = 1, inside.size do
			pause()
			local one = inside.item(i)
			if not one or one.node_type == "comment" then continue end
			local own_type, _, why = judged(now, inside, within, one)
			if why then out[#out + 1] = { at = one.value_from, why = why, entry = one, type = own_type } end
			local is_top = inside.at == language.WHOLE and inside.count == 1 and language.holds_others(one)
			if language.holds_others(one) and one.count > 0 then look(now, now.get_container_content(one.value_from, one.key), is_top and within or own_type, out, pause) end
		end
	end
	return { within = within_of, child = child, missing = missing, said = said, top = function() return description and descriptions.plain(description.data_type, names) or nil end, mistakes = function(doc, pause)
		--: is(doc, Doc); is(pause, Function({}, {}))
		local both, further, i = {}, {}, 1 --: is(both, List(Found)); is(further, List(Found))
		if description then
			local anew = doc.apart
			local apart = anew and anew() or doc
			look(apart, apart.get_container_content(language.WHOLE, ""), description.data_type, further, pause)
		end
		for _, one in ipairs(doc.mistakes(pause)) do
			local other = further[i]
			while other and other.at < one.byte_offset do
				both[#both + 1], i = other, i + 1
				other = further[i]
			end
			both[#both + 1] = { at = one.byte_offset, why = one.error_message, entry = nil, type = nil }
			pause()
		end
		for k = i, #further do
			both[#both + 1] = further[k]
			pause()
		end
		return both
	end }
end

return M
