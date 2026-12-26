-- What the impls for one program know about the Sessions and Entries that they told, and nobody else: how the program calls them. So a session that was read from a file can be
-- gone on with by the program.
--
--   known.new() -> a Known, for all impls of one program on one computer
--   Known: session(id, value), session_id(value) -> its id, or nil if it's of someone else. list_of(id) -> the list_entries of what was told last with this id, or nil
--     is_session(id) -> an is_same_as
--     entry_id(entry) -> an Id, or nil
--     text, thought, action, notice, unknown: make an Entry with this Id
--     with_point(entry, point): the same one, from which one can go on now
--   Id: session: the id of its session. id: what no other entry of it has, and it keeps. point: how the program calls what one can go on from, or nil
local results = require("results")
local sessions = require("agent_sessions.session")

local M = {}

--: Id = { session = String, id = String, point = Optional(String), at_unix_seconds = Optional(Number) }
--: Known = { session = Function({ String, sessions.Session }, {}), session_id = Function({ sessions.Session }, { Optional(String) }), list_of = Function({ String }, { Optional(Function({ results.Told(results.Part(sessions.Entry)) }, { results.Running })) }), is_session = Function({ String }, { Function({ sessions.Session }, { Boolean }) }), entry_id = Function({ sessions.Entry }, { Optional(Id) }), with_point = Function({ sessions.Entry, String }, { sessions.Entry }), text = Function({ Id, sessions.Speaker, String }, { sessions.Entry }), thought = Function({ Id, String }, { sessions.Entry }), action = Function({ Id, sessions.Doing, sessions.How, Optional(String) }, { sessions.Entry }), notice = Function({ Id, String, Boolean }, { sessions.Entry }), unknown = Function({ Id, String, String }, { sessions.Entry }) }

function M.new()
	local session_ids, entry_ids = weak_map(), weak_map()
	--: is(session_ids, Map(sessions.Session, String)); is(entry_ids, Map(sessions.Entry, Id))
	local lists = {}
	--: is(lists, Map(String, Function({ results.Told(results.Part(sessions.Entry)) }, { results.Running })))
	local function same(id)
		--: is(id, Id)
		return function(other)
			--: is(other, sessions.Entry)
			local theirs = entry_ids[other]
			return theirs ~= nil and theirs.session == id.session and theirs.id == id.id
		end
	end
	--: is_function(same, { Id }, { Function({ sessions.Entry }, { Boolean }) })
	local function keep(id, entry)
		--: is(id, Id)
		--: is(entry, sessions.Entry)
		entry_ids[entry] = id
		return entry
	end
	--: is_function(keep, { Id, sessions.Entry }, { sessions.Entry })
	local known = {
		session = function(id, value) session_ids[value], lists[id] = id, value.list_entries end,
		list_of = function(id) return lists[id] end,
		session_id = function(value) return session_ids[value] end,
		is_session = function(id)
			--: is(id, String)
			return function(other) return session_ids[other] == id end
		end,
		entry_id = function(entry) return entry_ids[entry] end,
		text = function(id, by, text)
			return keep(id, { is = "text", by = by, text = text, at_unix_seconds = id.at_unix_seconds, can_go_on_from = id.point ~= nil, is_same_as = same(id) })
		end,
		thought = function(id, text)
			return keep(id, { is = "thought", text = text, at_unix_seconds = id.at_unix_seconds, can_go_on_from = id.point ~= nil, is_same_as = same(id) })
		end,
		action = function(id, does, how, result)
			return keep(id, { is = "action", does = does, how = how, result = result, at_unix_seconds = id.at_unix_seconds, can_go_on_from = id.point ~= nil, is_same_as = same(id) })
		end,
		notice = function(id, text, is_trouble)
			return keep(id, { is = "notice", text = text, is_trouble = is_trouble, at_unix_seconds = id.at_unix_seconds, can_go_on_from = id.point ~= nil, is_same_as = same(id) })
		end,
		unknown = function(id, called, text)
			return keep(id, { is = "unknown", called = called, text = text, at_unix_seconds = id.at_unix_seconds, can_go_on_from = id.point ~= nil, is_same_as = same(id) })
		end,
		with_point = function(entry) return entry end,
	} --: is(known, Known)
	function known.with_point(entry, point)
		local old = entry_ids[entry]
		if not old then return entry end
		local id = { session = old.session, id = old.id, point = point, at_unix_seconds = old.at_unix_seconds } --: is(id, Id)
		if entry.is == "text" then return known.text(id, entry.by, entry.text) end
		if entry.is == "thought" then return known.thought(id, entry.text) end
		if entry.is == "action" then return known.action(id, entry.does, entry.how, entry.result) end
		if entry.is == "notice" then return known.notice(id, entry.text, entry.is_trouble) end
		return known.unknown(id, entry.called, entry.text)
	end
	return known
end
--: is_function(M.new, {}, { Known })

return M
