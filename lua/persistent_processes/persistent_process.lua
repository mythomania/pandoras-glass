-- Programs that are talked with in messages over their standard input and output, such as coding agents and language servers, and that another process can keep: then they go on while
-- nobody is connected, with all that was said. What the messages mean, nobody here knows. So this part hardly ever has to change, and one that was started by an older version of the app
-- can still be used by a newer one (persistent_processes.protocol).
--
--   KeptPrograms: follow_programs(follower): all there are now, and again after each change
--     start_program(new, told): the KeptProgram. With a kept_id that is there already, that one
--   ProgramAbout: kept_id: what no other has; whoever starts it makes it up. program_kind, program_note: for whoever finds it later: what sort of thing it is, and whatever they need
--     to know. runs_in_directory: a directory. None of them changes
--   NewProgram: program_path: absolute. program_variables: "NAME=value", all that it gets. message_framing: how its messages are told apart: "lines", or "content lengths" as in the
--     Language Server Protocol. lives_on: false: it ends with the connection over which it was started
--   KeptProgram: follow_happenings(after, follower): the messages with a greater number than `after`, those from before first, and what happens
--     write_message(writing, told): one message to the program, whole or not at all. heard_number: that of the last message by "us" that the writer has heard, 0 for none. If somebody else
--       has written since, nothing is written, as it could be an answer to what is answered already: "others wrote". writing_tag: what no other message has: with the same one, it's never
--       written twice
--     shorten_messages(shortening, told): some messages are kept no longer, by their numbers; told: whether the program still has to wait. stand_in_text: what stands in their place, with the number of the last one; nil: nothing.
--       One that isn't there any more is left out, or with stand_in_text it fails. is_loss: whether something is lost with them that nothing else says. Fails, and changes nothing, if
--       somebody who follows hasn't heard them all, unless the program has to wait: then that one has lost track
--     end_program(patience_ms, told): its input ends, and after patience_ms it's stopped. Done once it has ended. What was said stays until remove_program(told), which only one that has
--       ended allows
--   ProgramHappening.discriminator: "message": written_by: "program" or "us", whoever that was. stands_from: smaller than message_number if it stands for those from there on
--     "up to now": all from before was told. After each beginning, once. last_by_us: the number of the last message by "us", also if that isn't there any more. lost_messages: how many were
--       lost until now, in all. is_ended_by_then: "ended" comes next
--     "full": so much is kept that the program has to wait until something is shortened. Nothing is ever dropped by itself. kept_until: the number of the last message by then
--     "ended": it hears and says nothing any more. exit_status, ended_by_signal: nil: not known. end_reason: for people, if it's known. last_said: the end of what it wrote for people (its
--       standard error output), of which only that is kept. was_asked: whether end_program was called
--     "lost track": messages were shortened that this follower hasn't heard, so it can't be gone on from there. Only following from 0 helps. Nothing comes after it
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: MessageFraming = OneOf("lines", "content lengths")
--: WrittenBy = OneOf("program", "us")
--: ProgramAbout = { kept_id = results.Key(String), program_kind = String, program_note = results.Content(String), runs_in_directory = String }
--: NewProgram = { kept_id = String, program_kind = String, program_note = results.Content(String), runs_in_directory = String, program_path = String, program_words = List(String), program_variables = results.Confidential(List(String)), message_framing = MessageFraming, lives_on = Boolean }
--: KeptMessage = { discriminator = "message", message_number = Number, stands_from = Number, written_by = WrittenBy, message_text = results.Content(String), told_at_unix_seconds = Number }
--: UpToNow = { discriminator = "up to now", last_by_us = Number, lost_messages = Number, is_ended_by_then = Boolean }
--: Fullness = { discriminator = "full", has_to_wait = Boolean, kept_until = Number }
--: ProgramEnded = { discriminator = "ended", exit_status = Optional(Number), ended_by_signal = Optional(Number), end_reason = Optional(String), stderr_tail = results.Content(String), was_asked = Boolean }
--: LostTrack = { discriminator = "lost track" }
--: ProgramHappening = OneOf(KeptMessage, UpToNow, Fullness, ProgramEnded, LostTrack)
--: MessageWriting = { heard_number = Number, writing_tag = String, written_text = results.Content(String) }
--: MessageWritten = { discriminator = "written", written_number = Number }
--: OthersWrote = { discriminator = "others wrote" }
--: WriteOutcome = OneOf(MessageWritten, OthersWrote)
--: Shortening = { shortened_numbers = List(Number), stand_in_text = Optional(results.Content(String)), is_loss = Boolean }
local KeptProgram = {} --: is_interface(KeptProgram)
KeptProgram.kept_id = {} --: is_interface_field(KeptProgram.kept_id, results.Key(String))
KeptProgram.program_kind = {} --: is_interface_field(KeptProgram.program_kind, String)
KeptProgram.program_note = {} --: is_interface_field(KeptProgram.program_note, results.Content(String))
KeptProgram.runs_in_directory = {} --: is_interface_field(KeptProgram.runs_in_directory, String)
KeptProgram.most_kept_bytes = {} --: is_interface_field(KeptProgram.most_kept_bytes, Number)
KeptProgram.follow_happenings = {} --: is_interface_field(KeptProgram.follow_happenings, results.ReadOnly(Function({ Number, results.EventListener(ProgramHappening) }, { Running })))
KeptProgram.write_message = {} --: is_interface_field(KeptProgram.write_message, results.Idempotent(Function({ MessageWriting, results.ResultCallback(WriteOutcome) }, { Running })))
function KeptProgram.shorten_messages(shortening, on_shortened)
	--: is(shortening, Shortening); is(on_shortened, results.ResultCallback(Fullness))
	--: returns(Running)
end
KeptProgram.end_program = {} --: is_interface_field(KeptProgram.end_program, results.Idempotent(Function({ Number, results.ResultCallback(Nothing) }, { Running })))
KeptProgram.remove_program = {} --: is_interface_field(KeptProgram.remove_program, results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })))
local KeptPrograms = {} --: is_interface(KeptPrograms)
KeptPrograms.follow_programs = {} --: is_interface_field(KeptPrograms.follow_programs, results.ReadOnly(Function({ results.EventListener(List(KeptProgram)) }, { Running })))
KeptPrograms.start_program = {} --: is_interface_field(KeptPrograms.start_program, results.Idempotent(Function({ NewProgram, results.ResultCallback(KeptProgram) }, { Running })))
--: extends(NewProgram, ProgramAbout); extends(KeptProgram, ProgramAbout)

-- What writing told, as one of its cases.
function M.create_written_result(number)
	--: is(number, Number)
	--: returns(results.Result(WriteOutcome))
	local outcome = { discriminator = "written", written_number = number } --: is(outcome, WriteOutcome)
	return results.success(outcome)
end
function M.others_wrote()
	--: returns(results.Result(WriteOutcome))
	local outcome = { discriminator = "others wrote" } --: is(outcome, WriteOutcome)
	return results.success(outcome)
end

M.KeptProgram = KeptProgram
M.KeptPrograms = KeptPrograms
return M
