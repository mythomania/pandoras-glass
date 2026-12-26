-- A mailbox on a server that speaks IMAP (net.imap).
--
--   imap_mailbox({ tools, connection, name }) -> a mail.Mailbox. name: of the mailbox on the server, such as "INBOX"
--     connection: that nobody else uses, as only one mailbox can be open in it
--
-- Mails are removed with UID EXPUNGE (RFC 4315, and part of RFC 9051): without it, a server would also remove what others have marked to be. If
-- it has none, removing fails.
local json = require("web.json")
local mails = require("mails.mail")
local message = require("mails.message")
local http = require("net.http")
local imap = require("services.imap")
local outcomes = require("services.outcomes")
local results = require("results")
local schema = require("net.schema")
local services = require("net.service")

--: Options = { tools = results.Tools, connection = services.Connection, name = String }
--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Mail = mails.Mail
--: local Json = json.Json
--: Fail = Function({ results.Trouble }, {})

-- How many mails are told at a time, and when to look again if the server refused to show the mailbox.
local PART, AGAIN_MS = 50, 60000

local MONTHS = { jan = 1, feb = 2, mar = 3, apr = 4, may = 5, jun = 6, jul = 7, aug = 8, sep = 9, oct = 10, nov = 11, dec = 12 }
--: is(MONTHS, Map(String, Number))

local function object(fields)
	--: is(fields, Map(String, Json))
	local value = { is = "object", fields = fields } --: is(value, Json)
	return value
end
local function items(list)
	--: is(list, List(Json))
	local value = { is = "list", items = list } --: is(value, Json)
	return value
end
local function field(value, name)
	--: is(value, Optional(Json))
	--: is(name, String)
	local fields = schema.fields(value)
	return fields and fields[name]
end
--: is_function(field, { Optional(Json), String }, { Optional(Json) })
local function each(value)
	--: is(value, Optional(Json))
	return schema.items(value) or {}
end
--: is_function(each, { Optional(Json) }, { List(Json) })
local function text(value)
	--: is(value, Optional(Json))
	return schema.text(value) or ""
end

-- RFC 9051: date-time
local function seconds(date)
	--: is(date, String)
	local day, month, year, hour, minute, second, sign, hours, minutes = date:match("(%d+)%-(%a+)%-(%d+) (%d+):(%d+):(%d+) ([+-])(%d%d)(%d%d)")
	if not day or not month or not year or not hour or not minute or not second or not hours or not minutes then return 0 end
	local off = ((tonumber(hours) or 0) * 3600 + (tonumber(minutes) or 0) * 60) * (sign == "-" and -1 or 1)
	return http.days(tonumber(year) or 1970, MONTHS[month:lower()] or 1, tonumber(day) or 1) * 86400 + (tonumber(hour) or 0) * 3600 + (tonumber(minute) or 0) * 60 + (tonumber(second) or 0) - off
end
--: is_function(seconds, { String }, { Number })

local function persons(value)
	--: is(value, Optional(Json))
	local all = {}
	--: is(all, List(mails.Person))
	for _, one in ipairs(each(value)) do
		local mailbox, host = text(field(one, "addr-mailbox")), text(field(one, "addr-host"))
		-- Without a host it's the name of a group, or its end.
		if host ~= "" then all[#all + 1] = { name = message.words(text(field(one, "addr-name"))), address = mailbox .. "@" .. host } end
	end
	return all
end
--: is_function(persons, { Optional(Json) }, { List(mails.Person) })

-- What the server told about mails, by their numbers.
local function fetched(data)
	--: is(data, List(Json))
	local found = {}
	--: is(found, Map(Number, Map(String, Json)))
	for _, one in ipairs(data) do
		local fetch, all, number = field(field(one, "word"), "FETCH"), {}, nil
		--: is(all, Map(String, Json))
		for _, list in ipairs({ "msg-att-dynamic", "msg-att-static" }) do
			for _, about in ipairs(each(field(fetch, list))) do
				for name, value in pairs(schema.fields(about) or {}) do all[name] = value end
			end
		end
		number = schema.number(all.UID)
		if number then found[number] = all end
	end
	return found
end
--: is_function(fetched, { List(Json) }, { Map(Number, Map(String, Json)) })

return function(options)
	--: is(options, Options)
	local tools, connection, name = options.tools, options.connection, options.name
	local M = {}
	-- Of the mailbox that is open now: what its numbers are worth (UIDVALIDITY), nil if none is; and the number that the next mail gets.
	local validity, next_number = nil, nil
	--: is(validity, Optional(Number)); is(next_number, Optional(Number))
	local followers, is_watched = {}, false
	--: is(followers, Set(Function({ services.Happening }, {})))
	local function tell(happening)
		--: is(happening, services.Happening)
		local all = {}
		--: is(all, List(Function({ services.Happening }, {})))
		for hear in pairs(followers) do all[#all + 1] = hear end
		for _, hear in ipairs(all) do if followers[hear] then hear(happening) end end
	end
	-- What a server tells of new mails while it answers something else comes with that answer, and nobody else hears it.
	local function notice(data)
		--: is(data, List(Json))
		for _, one in ipairs(data) do
			if field(one, "EXISTS") then return tools.wake(function() tell({ is = "changed", what = "EXISTS", value = one }) end, tools.now_ms()) end
		end
	end

	local function trouble(outcome, is_change)
		--: is(outcome, services.Outcome)
		--: is(is_change, Boolean)
		-- The session was a new one, in which no mailbox was open yet.
		if outcome.is == "refused" and not validity then return { is = "not now", why = "the connection was interrupted", again_in_ms = 0 } end
		return outcomes.trouble(outcome, is_change)
	end
	--: is_function(trouble, { services.Outcome, Boolean }, { results.Trouble })

	-- Opens the mailbox unless it is.
	local function open(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Fail)
		--: is(next_, Function({ Number }, {}))
		local follow = connection.follow
		if follow and not is_watched then
			is_watched = true
			follow(function(happening)
				local is_same_session = happening.is == "changed"
				if not is_same_session then validity = nil end
				tell(happening)
			end)
		end
		local own = validity
		if own then return next_(own) end
		steps.now(imap.select(connection, { mailbox = name }, function(answer, outcome)
			if not answer then return fail(outcomes.trouble(outcome, false)) end
			local now, following = 0, nil
			for _, one in ipairs(answer.data) do
				local code = field(field(one, "resp-text"), "resp-text-code")
				now = schema.number(field(code, "UIDVALIDITY")) or now
				following = schema.number(field(code, "UIDNEXT")) or following
			end
			validity, next_number = now, following
			next_(now)
		end))
	end

	-- As open, for something that is done to a mail that was told before.
	local function open_again(steps, before, fail, next_)
		--: is(steps, results.Steps)
		--: is(before, Number)
		--: is(fail, Fail)
		--: is(next_, Function({}, {}))
		open(steps, fail, function(now)
			if now ~= before then return tools.wake(function() fail(results.failed("the server has forgotten which mail this was")) end, tools.now_ms()) end
			next_()
		end)
	end

	-- wanted: what of each mail. next_ gets the mails that are there.
	local function fetch(steps, numbers, wanted, fail, next_)
		--: is(steps, results.Steps)
		--: is(numbers, List(Number))
		--: is(wanted, List(Json))
		--: is(fail, Fail)
		--: is(next_, Function({ Map(Number, Map(String, Json)) }, {}))
		if #numbers == 0 then return next_({}) end
		steps.now(imap.uid_fetch(connection, { ["sequence-set"] = table.concat(numbers, ","), word = items(wanted) }, function(answer, outcome)
			if not answer then return fail(trouble(outcome, false)) end
			notice(answer.data)
			next_(fetched(answer.data))
		end))
	end

	local function mails_of(steps, own, numbers, fail, next_)
		--: is(steps, results.Steps)
		--: is(own, Number)
		--: is(numbers, List(Number))
		--: is(fail, Fail)
		--: is(next_, Function({ List(Mail) }, {}))
		fetch(steps, numbers, { "UID", "FLAGS", "INTERNALDATE", "ENVELOPE" }, fail, function(found)
			local all = {}
			--: is(all, List(Mail))
			for _, number in ipairs(numbers) do
				local about = found[number]
				-- nil: it was removed since.
				if about and about.ENVELOPE then all[#all + 1] = M.mail(own, number, about) end
			end
			next_(all)
		end)
	end

	local function search(steps, keys, fail, next_)
		--: is(steps, results.Steps)
		--: is(keys, List(Json))
		--: is(fail, Fail)
		--: is(next_, Function({ List(Number) }, {}))
		-- What came since isn't found until the server has told of it, which it may put off until it's asked (RFC 9051, section 7).
		steps.now(imap.noop(connection, {}, function(news, noticed)
			if not news then return fail(trouble(noticed, false)) end
			notice(news.data)
			steps.now(imap.uid_search(connection, { ["search-return-opts"] = nil, ["search-program"] = { CHARSET = nil, ["search-key"] = keys } }, function(answer, outcome)
				if not answer then return fail(trouble(outcome, false)) end
				notice(answer.data)
				local numbers, is_told = {}, false
				--: is(numbers, List(Number))
				for _, one in ipairs(answer.data) do
					local list = field(one, "SEARCH")
					is_told = is_told or list ~= nil
					for _, number in ipairs(each(list)) do numbers[#numbers + 1] = schema.number(number) or 0 end
				end
				if not is_told then return fail(outcomes.no_answer(false)) end
				table.sort(numbers, function(a, b) return a > b end)
				next_(numbers)
			end))
		end))
	end

	local function mark(own, number, sign, flag, steps, fail, next_)
		--: is(own, Number)
		--: is(number, Number)
		--: is(sign, String)
		--: is(flag, String)
		--: is(steps, results.Steps)
		--: is(fail, Fail)
		--: is(next_, Function({}, {}))
		open_again(steps, own, fail, function()
			steps.now(imap.uid_store(connection, { ["sequence-set"] = ("%d"):format(number), ["store-att-flags"] = { word = sign, FLAGS = { [".SILENT"] = nil, word = items({ flag }) } } }, function(answer, outcome)
				if not answer then return fail(trouble(outcome, true)) end
				notice(answer.data)
				next_()
			end))
		end)
	end

	function M.mail(own, number, about)
		--: is(own, Number)
		--: is(number, Number)
		--: is(about, Map(String, Json))
		local envelope, is_read = about.ENVELOPE, false
		for _, flag in ipairs(each(about.FLAGS)) do is_read = is_read or text(flag):lower() == "\\seen" end
		local function marked(sign)
			--: is(sign, String)
			return function(told)
				--: is(told, results.Told(Mail))
				local steps = results.steps()
				mark(own, number, sign, "\\Seen", steps, told, function()
					mails_of(steps, own, { number }, function() told({ is = "unclear", why = "the server doesn't say whether it was marked" }) end, function(all)
						--: is(all, List(Mail))
						local now = all[1]
						if now then told(results.done(now)) else told(results.failed("the mail isn't there any more")) end
					end)
				end)
				return steps.running
			end
		end
		--: is_function(marked, { String }, { Function({ results.Told(Mail) }, { Running }) })
		return { sender = persons(field(envelope, "env-from"))[1], recipients = persons(field(envelope, "env-to")), copy_recipients = persons(field(envelope, "env-cc")),
			subject = message.words(text(field(envelope, "env-subject"))), message_id = text(field(envelope, "env-message-id")), arrived_at_unix_seconds = seconds(text(about.INTERNALDATE)), is_read = is_read,
			read = function(told)
				local steps = results.steps()
				open_again(steps, own, told, function()
					fetch(steps, { number }, { object({ ["BODY.PEEK"] = object({ section = object({}) }) }) }, told, function(found)
						local bytes = schema.text(field(found[number] and found[number].BODY, "nstring"))
						if bytes then told(results.done(message.read(bytes))) else told(results.failed("the mail isn't there any more")) end
					end)
				end)
				return steps.running
			end,
			mark_as_read = marked("+"), mark_as_unread = marked("-"),
			remove = function(told)
				local steps = results.steps()
				mark(own, number, "+", "\\Deleted", steps, told, function()
					steps.now(imap.uid_expunge(connection, { ["sequence-set"] = ("%d"):format(number) }, function(answer, outcome)
						if answer then
							notice(answer.data)
							return told(results.nothing)
						end
						local why = trouble(outcome, true)
						-- Else it would go as soon as anybody clears up.
						mark(own, number, "-", "\\Deleted", results.steps(), function() end, function() end)
						told(why)
					end))
				end)
				return steps.running
			end }
	end
	--: is_function(M.mail, { Number, Number, Map(String, Json) }, { Mail })

	-- The mails with these numbers, from `at` on.
	local function part(steps, own, numbers, at, told)
		--: is(steps, results.Steps)
		--: is(own, Number)
		--: is(numbers, List(Number))
		--: is(at, Number)
		--: is(told, results.Told(results.Part(Mail)))
		local now = {}
		--: is(now, List(Number))
		for i = at, math.min(at + PART - 1, #numbers) do now[#now + 1] = numbers[i] end
		mails_of(steps, own, now, told, function(all)
			told(results.part(all, at + PART <= #numbers and function(more)
				local others = results.steps()
				open_again(others, own, more, function() part(others, own, numbers, at + PART, more) end)
				return others.running
			end or nil))
		end)
	end
	--: is_function(part, { results.Steps, Number, List(Number), Number, results.Told(results.Part(Mail)) }, {})

	return {
		list_mails = function(told)
			local steps = results.steps()
			open(steps, told, function(own)
				search(steps, { "ALL" }, told, function(numbers) part(steps, own, numbers, 1, told) end)
			end)
			return steps.running
		end,
		follow_new_mails = function(given)
			--: is(given, results.Follower(Mail))
			local steps, is_over, follower = results.steps(), false, results.steady(given)
			-- from: the number from which on mails are new, among those of `own`.
			local own, from, is_looking, is_again = nil, 0, false, false
			--: is(own, Optional(Number))
			local look

			local function looked()
				is_looking = false
				if is_again and not is_over then look() end
			end
			local function fail(result)
				--: is(result, results.Trouble)
				if is_over then return end
				follower.interrupted(results.why(result))
				is_looking = false
				tools.wake(function() if not is_over then look() end end, tools.now_ms() + AGAIN_MS)
			end
			look = function()
				is_again = is_looking
				if is_looking then return end
				is_looking = true
				open(steps, fail, function(now)
					-- At first, and after the server has numbered all anew, nobody can say which ones are new: those from then on.
					local is_known, is_first = own == now, own == nil
					if not is_known then own, from = now, next_number or 1 end
					search(steps, { object({ UID = ("%d:*"):format(math.max(from, 1)) }) }, fail, function(numbers)
						--: is(numbers, List(Number))
						local fresh = {}
						--: is(fresh, List(Number))
						-- "n:*" gives the last mail, too, if it's before n.
						for i = #numbers, 1, -1 do if (numbers[i] or 0) >= from then fresh[#fresh + 1] = numbers[i] end end
						mails_of(steps, now, is_known and fresh or {}, fail, function(all)
							--: is(all, List(Mail))
							if is_over then return end
							from = math.max(from, (fresh[#fresh] or 0) + 1)
							follower.started({ can_have_missed_some = not is_known and not is_first })
							for _, one in ipairs(all) do if not is_over then follower.heard(one) end end
							looked()
						end)
					end)
				end)
			end
			--: is_function(look, {}, {})
			local function hear(happening)
				--: is(happening, services.Happening)
				if happening.is == "away" then follower.interrupted(happening.why)
				else look() end
			end
			followers[hear] = true
			look()
			return { stop = function()
				is_over = true
				followers[hear] = nil
				steps.running.stop()
			end }
		end,
	}
end
