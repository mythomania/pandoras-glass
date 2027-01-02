-- Talking with a kept program as one of perhaps several clients, any of which can come and go. What is known of a program is only what its messages say, those to it, too: whoever hears
-- them from the first one on knows as much as one that was there all the time. So whatever has to be said to it follows from that as well, and is said once, whoever says it.
--
--   talking.new(tools, random, program, uses) -> a ProgramTalk. random(count_bytes)
--   talking.random_name(random) -> a text that no other has
--   TalkUses: heard_message(message): each, in their order, and first those from before
--     next_due(number) -> what has to be said now by what was heard, or nil. Asked again after each message. number: it's greater than 0 and no other message by "us" gets it, for ids
--     heard_those_before(lost_messages, is_ended): those from before were heard. is_ended: has_ended comes next
--     waits_in_vain(): so much is kept that the program has to wait, and nothing of it may go. Once
--     has_ended(ending): nil: it was lost track of. Nothing comes after it
--   ProgramTalk: say_message(make, told): make(number) -> the message, or nil and why there's none any more: it's asked when it can be said, and again if somebody else said something just then.
--       told: once it was heard, so heard_message had it before
--     drop_heard(numbers, stand_in_text): nothing is lost with them
--     may_be_lost(number, count_bytes): it can go as a loss if there's no more room, the first ones first
--     leave_program(): the program goes on without this client
local kept_programs = require("persistent_processes.persistent_process")
local results = require("results")

local M = {}

--: TalkBasics = { next_due = Function({ Number }, { Optional(String) }), on_history_replayed = Function({ Number, Boolean }, {}), on_program_blocked = Function({}, {}), has_ended = Function({ Optional(kept_programs.ProgramEnded) }, {}) }
--: is_data_type(TalkBasics)
--: extends(TalkUses, TalkBasics)
--: TalkUses = { on_kept_message = Function({ kept_programs.KeptMessage }, {}), next_due = Function({ Number }, { Optional(String) }), on_history_replayed = Function({ Number, Boolean }, {}), on_program_blocked = Function({}, {}), has_ended = Function({ Optional(kept_programs.ProgramEnded) }, {}) }
--: is_data_type(TalkUses)
--: MakeMessage = Function({ Number }, { Optional(String), Optional(String) })
--: MessageClient = { say_message = Function({ MakeMessage, results.ResultCallback(results.NoValue) }, {}), drop_heard = Function({ List(Number), Optional(String) }, {}), may_be_lost = Function({ Number, Number }, {}), leave_program = Function({}, {}) }
--: QueuedMessage = { make_message = MakeMessage, said_to = results.ResultCallback(results.NoValue) }
-- sent_after: the last message by "us" when it was made. sent_number: its own, once that's known
--: SentMessage = { sent_after = Number, sent_number = Optional(Number), of_saying = Optional(QueuedMessage) }
--: Losable = { losable_number = Number, losable_bytes = Number }

-- Until something is tried again that the program had no room for, or that others prevented (ms).
local AGAIN_MS = 500
-- How much goes at once when there's no more room, of what may be kept.
local MOST_LOST = 0.5

function M.random_name(random)
	--: is(random, Function({ Number }, { String }))
	--: returns(String)
	return (random(12):gsub(".", function(one)
		--: is(one, String)
		return ("%02x"):format(one:byte() or 0)
	end))
end

function M.new(tools, random, program, uses)
	--: is(tools, results.EventLoop); is(random, Function({ Number }, { String })); is(program, kept_programs.KeptProgram); is(uses, TalkUses)
	--: returns(MessageClient)
	local waiting, losable, first_losable, last_losable = {}, {}, 1, 0
	--: is(waiting, List(QueuedMessage)); is(losable, Map(Number, Losable))
	local last, stale, sent, is_there, is_over, is_full, is_losing, was_in_vain = 0, -1, nil, false, false, false, false, false
	--: is(sent, Optional(SentMessage))
	local unlost = nil --: is(unlost, Optional(List(Number)))
	-- is_sure: there's no room, although all that is kept was heard, and what isn't needed of it was dropped.
	local is_sure, last_heard, asks_after = false, 0, 0
	local pump

	local function trouble(saying, result)
		--: is(saying, Optional(QueuedMessage))
		--: is(result, results.ErrorResult)
		--: returns()
		if saying then saying.said_to(result) end
	end
	-- It's done once it was both told and heard, whichever is first.
	local function look_at_sent()
		local own = sent
		local number = own and own.sent_number
		if not own or not number or last < number then return end
		sent = nil
		local saying = own.of_saying
		if saying then saying.said_to(results.success_without_value) end
	end
	local function send(text, saying)
		--: is(text, String)
		--: is(saying, Optional(QueuedMessage))
		--: returns()
		local own = { sent_after = last, of_saying = saying } --: is(own, SentMessage)
		sent = own
		program.write_message({ heard_number = last, writing_tag = M.random_name(random), written_text = text }, function(result)
			if is_over or sent ~= own then return end
			if result.discriminator ~= "done" then
				sent = nil
				trouble(saying, result)
				-- What has to be said has to be said later then.
				tools.schedule(pump, tools.now_ms() + AGAIN_MS)
				return
			end
			local outcome = result.value
			if outcome.discriminator == "written" then own.sent_number = outcome.written_number
			else
				-- It's made anew once it's heard what they said.
				sent, stale = nil, own.sent_after
				if saying then table.insert(waiting, 1, saying) end
			end
			look_at_sent()
			pump()
		end)
	end
	function pump()
		--: returns()
		while is_there and not is_over and not sent and last ~= stale do
			local due = uses.next_due(last + 1)
			if due then return send(due, nil) end
			local saying = table.remove(waiting, 1)
			if not saying then return end
			local text, why = saying.make_message(last + 1)
			if text then return send(text, saying) end
			saying.said_to(results.failed(why or "it can't be said any more"))
		end
	end

	local function lose()
		--: returns()
		if not is_full or is_losing or is_over then return end
		if not is_sure then
			if last_heard < asks_after then return end
			is_losing = true
			local none, heard_by_then = {}, last_heard --: is(none, List(Number))
			-- It's answered after all that was asked to be dropped before.
			program.shorten_messages({ shortened_numbers = none, is_loss = false }, function(result)
				is_losing = false
				if result.discriminator == "done" then
					is_full, asks_after = result.value.has_to_wait, result.value.kept_until
					is_sure = asks_after <= heard_by_then
					return lose()
				end
				tools.schedule(lose, tools.now_ms() + AGAIN_MS)
			end)
			return
		end
		local before = unlost
		local numbers, bytes = before or {}, 0
		--: is(numbers, List(Number))
		while not before and bytes < program.most_kept_bytes * MOST_LOST do
			local one = losable[first_losable]
			if not one then break end
			losable[first_losable] = nil
			first_losable = first_losable + 1
			numbers[#numbers + 1], bytes = one.losable_number, bytes + one.losable_bytes
		end
		if #numbers == 0 then
			if not was_in_vain then uses.on_program_blocked() end
			was_in_vain = true
			return
		end
		table.sort(numbers)
		is_losing, unlost = true, nil
		program.shorten_messages({ shortened_numbers = numbers, is_loss = true }, function(result)
			is_losing = false
			if result.discriminator == "done" then
				is_full, is_sure, asks_after = result.value.has_to_wait, false, result.value.kept_until
				return lose()
			end
			unlost = numbers
			tools.schedule(lose, tools.now_ms() + AGAIN_MS)
		end)
	end

	local following = nil --: is(following, Optional(results.Operation))
	local function finish(ending)
		--: is(ending, Optional(kept_programs.ProgramEnded))
		--: returns()
		if is_over then return end
		is_over = true
		if following then following.cancel() end
		local all, own = waiting, sent
		waiting, sent = {}, nil
		uses.has_ended(ending)
		trouble(own and own.of_saying, { discriminator = "unclear", error_message = "the program ended before it's known whether it got that" })
		for _, one in ipairs(all) do one.said_to(results.failed("the program has ended")) end
	end
	following = program.follow_happenings(0, { on_started = function() end, on_interrupted = function() end, on_event = function(happening)
		if is_over then return end
		if happening.discriminator == "message" then
			if happening.written_by == "us" then last = happening.message_number end
			last_heard = happening.message_number
			uses.on_kept_message(happening)
			lose()
			look_at_sent()
			pump()
		elseif happening.discriminator == "up to now" then
			last, is_there = math.max(last, happening.last_by_us), true
			uses.on_history_replayed(happening.lost_messages, happening.is_ended_by_then)
			pump()
		elseif happening.discriminator == "full" then
			is_full, is_sure, asks_after = happening.has_to_wait, false, happening.kept_until
			lose()
		elseif happening.discriminator == "ended" then finish(happening)
		else finish(nil) end
	end })

	return { say_message = function(make, told)
		if is_over then return tools.schedule(function() told(results.failed("the program has ended")) end, tools.now_ms()) end
		waiting[#waiting + 1] = { make_message = make, said_to = told }
		-- Not before this has returned.
		tools.schedule(function() pump() end, tools.now_ms())
	end, drop_heard = function(numbers, stand_in_text)
		if is_over or #numbers == 0 then return end
		table.sort(numbers)
		program.shorten_messages({ shortened_numbers = numbers, stand_in_text = stand_in_text, is_loss = false }, function() end)
	end, may_be_lost = function(number, count_bytes)
		last_losable = last_losable + 1
		losable[last_losable] = { losable_number = number, losable_bytes = count_bytes }
		lose()
	end, leave_program = function()
		is_over = true
		if following then following.cancel() end
	end }
end

return M
