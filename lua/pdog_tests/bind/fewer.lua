-- Leaves out each claim about a shipped library, one at a time. No function may become callable by that, and one that stays
-- callable may only accept less, or say less about its result.
--
--   luajit lua/pdog_tests/bind/run.lua fewer <libc|harfbuzz|box3d|ffmpeg|sqlite>
--
-- For a claim about a type or a field, looks at everything that is callable; else at the function that it's about, also at
-- those that aren't callable.
local outside = ...
local name = outside.arguments[1]
local derive = require("bind.call_plan_builder")
local wrappers = require("bind.wrappers")

-- What a function can still be called without. Each only lets it accept more, or makes a result say more: may_be_null and
-- takes_reference allow an argument; is_flags allows more numbers; only_reads allows memory that can't be written;
-- without only_writes, what the memory holds is checked; is_new allows a use of an object; without is_called_through, any
-- call may call back; without empties_place, bytes are kept for longer; without is_written_on_failure, an object that
-- came with a failure is never freed; the others are about the type of a result.
local HARMLESS = { may_be_null = true, takes_reference = true, is_flags = true, only_reads = true, only_writes = true,
	is_new = true, never_null = true, sets_errno = true, is_boolean = true, is_zero_on_success = true, tells_version = true,
	is_called_through = true, empties_place = true, is_written_on_failure = true }
-- What takes less than its type allows, or gives less than it seems. Nothing in a header hints at that, so nobody asks for it
-- when it's missing: lua/bind/from_headers/c_assertions.lua reads these in source code that checks its arguments, and lua/pdog_tests/bind/any.lua finds
-- by trying what is still missing.
for word in ([[are_apart are_apart_in_turn are_below are_together_between belongs_to changes_limits is_another is_at_most
	is_between is_bits is_called_on_other_threads is_false is_finished is_id is_never is_never_after is_never_for is_only_for is_only_through
	is_sealed is_set_by_library is_true is_unfinished_until is_unit may_change starts_threads]]):gmatch("%S+") do
	HARMLESS[word] = true
end
-- Looked at one by one.
local EXPECTED = {
	-- These two are refused until something is built, so without them nothing stands in the way.
	["b2Replay_GetWorldId may_change"] = true, ["b3RecPlayer_GetWorldId may_change"] = true,
	["b2SetLengthUnitsPerMeter changes_limits"] = true, ["b3SetLengthUnitsPerMeter changes_limits"] = true,
	-- A language lives forever, so nobody has to keep it.
	["hb_buffer_set_language is_kept_by"] = true,
	-- Syzkaller says only_reads, which is wrong.
	["poll reads_and_writes"] = true,
	-- Nobody has said who closes it, so it can't be called. Without this claim its result is a plain number, which nothing takes for a file.
	["inotify_init is_handle"] = true,
	-- What `open` says about these holds for this case too.
	["open.O_CREAT is_one_of"] = true,
}

local entry = require("bind.libraries")(outside.root .. "/")[name]
local library = assert(require("bind.library")(entry, outside.read, outside.platform))

-- The wrapper of each function that is callable, by name.
local function callable(claims, names)
	local derived = derive({ header = library.header, claims = claims, version = entry.version, names = names, platform = outside.platform })
	local missing, texts = {}, {}
	for _, one in ipairs(derived.missing) do
		missing[one.name] = true
	end
	for own_name, text in pairs(wrappers.describe(derived.library).calls) do
		if not missing[own_name] then
			texts[own_name] = text
		end
	end
	return texts
end

local names, known = {}, {}
for _, claim in ipairs(library.claims) do
	local subject = claim.subject
	if subject ~= "" and not known[subject] and (library.header.functions[subject:match("^[^.]*")] or subject:find(".", 1, true)) then
		known[subject] = true
		names[#names + 1] = subject
	end
end
table.sort(names)
local all = callable(library.claims, names)
local good = {}
for own_name in pairs(all) do
	good[#good + 1] = own_name
end
table.sort(good)

local wrong, changed, refused = 0, 0, 0
local function say(claim, text)
	wrong = wrong + 1
	outside.print(("%s without %s, which is in %s: %s"):format(claim.subject, claim.name, claim.file, text))
end
for left_out, claim in ipairs(library.claims) do
	local asked = {}
	if claim.subject == "" then
		asked = good
	else
		for _, own_name in ipairs(names) do
			if own_name == claim.subject or own_name:sub(1, #claim.subject + 1) == claim.subject .. "." then
				asked[#asked + 1] = own_name
			end
		end
	end
	if #asked > 0 then
		local claims = {}
		for index, one in ipairs(library.claims) do
			if index ~= left_out then
				claims[#claims + 1] = one
			end
		end
		local now = callable(claims, asked)
		for _, own_name in ipairs(asked) do
			if now[own_name] and not all[own_name] and not EXPECTED[own_name .. " " .. claim.name] then
				say(claim, own_name .. " can be called then")
			elseif all[own_name] and not now[own_name] then
				refused = refused + 1
			elseif now[own_name] ~= all[own_name] then
				changed = changed + 1
				if not HARMLESS[claim.name] and not EXPECTED[own_name .. " " .. claim.name] then
					say(claim, own_name .. " is another function then")
				end
			end
		end
	end
end
outside.print(("%d claims, %d functions callable: without a claim, %d times one isn't, and %d times it accepts or says less"):format(
	#library.claims, #good, refused, changed))
outside.exit(wrong == 0)
