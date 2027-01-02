-- Puts each word that a claim can have into each place of one function that has all kinds of parameters: once in addition
-- to all that is true, and once instead of each claim that is. What gets through is listed below, and somebody has looked
-- at each: is it a fact that a rule uses, and does it answer the same question?
--
--   luajit lua/pdog_tests/bind/run.lua words [show]
--
-- With `show`, prints what gets through.
local outside = ...
local require = outside.require
local open_library = require("bind.library")
local HEADER = [[
typedef struct { int a; const unsigned char *p; unsigned long size; } row_t;
typedef struct ob_s ob_t;
typedef int (*cb_t)(ob_t *it, unsigned number, void *data);
ob_t *mk(void); void fr(ob_t *o);
ob_t *f(ob_t *o, ob_t *q, unsigned char *a, unsigned n, const row_t *r, int k, const char *t, cb_t c, void *d, unsigned *w);
]]
local ABOUT_TYPES = { "needs_no_start()", "takes_any_order(ob_t)", "takes_any(row_t.a)", "is_length_of(row_t.size, row_t.p)" }
local TRUE = { "keeps_nothing(o)", "is_kept_by(q, o)", "keeps_nothing(a)", "is_length_of(n, a)", "takes_any(a)", "keeps_nothing(r)",
	"is_one(r)", "keeps_nothing(r.p)", "takes_any(r.p)", "takes_any(k)", "is_string(t)", "takes_any(t)", "is_kept_by(t, o)",
	"is_called_until(c, o)", "is_data_for(d, c)", "is_data_for(c.data, c)", "takes_any_answer(c)", "is_answer_after_error(c, 0)",
	"is_valid_during(c.it, c)", "is_new(c.it)", "keeps_nothing(w)", "only_writes(w)", "is_one(w)", "points_into(result, o)",
	"never_fails()" }
-- What each letter of a word's shape stands for, see WORDS in call_plan_builder.lua.
local PLACES = { s = { "o", "q", "a", "n", "r", "r.p", "r.a", "k", "t", "c", "c.it", "c.number", "c.data", "d", "w", "result" },
	p = { "o", "q", "a", "n", "t", "c", "w", "result" }, v = { "0" }, f = { "fr", "mk" }, t = { '"row_t"', '"int"' }, c = { "NULL", "0" },
	x = { "o" }, a = { "o", "fr" }, k = { "ob_t" }, e = { "row_t.a" } }

local function missing(without, with)
	local lines = {}
	local function say(claim)
		lines[#lines + 1] = "--: " .. claim .. '\n--:   documented("x 1", "x")'
	end
	for _, claim in ipairs(ABOUT_TYPES) do
		say(claim)
	end
	lines[#lines + 1] = "--: function c.fr(o)"
	say("releases(o)")
	lines[#lines + 1] = "--: end\n--: function c.f(o, q, a, n, r, k, t, c, d, w)"
	for _, claim in ipairs(TRUE) do
		if claim ~= without then
			say(claim)
		end
	end
	if with then
		say(with)
	end
	lines[#lines + 1] = "--: end\n"
	local files = { ["x.h"] = HEADER, ["x.claims"] = table.concat(lines, "\n") }
	local library = assert(open_library({ name = "x", version = "x 1", headers = { "x.h" }, directories = { "" }, defines = {},
		claims = { "x.claims" }, root = "", kept = "", builds = {} }, function(path)
			return files[path]
		end, "linux-x86_64"))
	return library:derive({ "f" }).missing
end

local through, needed = {}, {}
local function through_with(claim)
	local list = missing(nil, claim)
	if #list == 0 then
		through[#through + 1] = "+ " .. claim
	end
	for _, one in ipairs(list) do
		-- What is wrong with the claim itself stays wrong.
		if one.question:find("isn't understood", 1, true) or one.question:find("can't be about", 1, true)
			or one.question:find("isn't supported", 1, true) then
			return
		end
	end
	for _, one in ipairs(needed) do
		if one ~= claim and #missing(one, claim) == 0 then
			through[#through + 1] = "- " .. one .. " + " .. claim
		end
	end
end
local tried = 0
local function fill(word, shape, at, given)
	if at > #shape then
		tried = tried + 1
		through_with(word .. "(" .. table.concat(given, ", ") .. ")")
		return
	end
	for _, one in ipairs(PLACES[shape:sub(at, at)]) do
		given[at] = one
		fill(word, shape, at + 1, given)
		given[at] = nil
	end
end
assert(#missing() == 0)
for _, one in ipairs(TRUE) do
	-- The others only allow more.
	if #missing(one) > 0 then
		needed[#needed + 1] = one
	end
end
local words = outside.read(outside.root .. "/lua/bind/call_plan_builder.lua"):match("for word, question, shape in %(%[%[(.-)%]%]%)")
for word, shape in words:gmatch("([%w_]+):%w*:([%l*]*)") do
	fill(word, shape:gsub("%*", ""):sub(1, 3), 1, {})
	-- Its factor is optional, and can't be 0.
	if word == "is_at_most" then fill(word, "sp", 1, {}) end
end

local EXPECTED = [[
+ is_string(t)
+ is_length_of(n, a)
- is_one(r) + is_length_of(n, r)
- is_string(t) + is_length_of(n, t)
- is_one(w) + is_length_of(n, w)
- is_length_of(n, a) + is_size_of(n, a)
- is_one(r) + is_size_of(n, r)
- is_string(t) + is_size_of(n, t)
- is_one(w) + is_size_of(n, w)
- is_one(r) + has_length(r, 0)
- is_string(t) + has_length(t, 0)
- is_one(w) + has_length(w, 0)
+ is_one(o)
+ is_one(q)
+ is_one(r)
- is_string(t) + is_one(t)
+ is_one(c.it)
+ is_one(w)
+ is_data_for(c.data, c)
- is_data_for(d, c) + is_data_for(d, o)
- is_data_for(d, c) + is_data_for(d, q)
+ is_data_for(d, c)
- is_data_for(d, c) + is_data_for(d, result)
+ is_handle(o, ob_t)
+ is_handle(q, ob_t)
+ is_handle(c.it, ob_t)
+ is_handle(result, ob_t)
+ points_to(r, "row_t")
+ is_plain(a)
+ keeps_nothing(o)
- is_kept_by(q, o) + keeps_nothing(q)
+ keeps_nothing(a)
+ keeps_nothing(r)
+ keeps_nothing(r.p)
- is_kept_by(t, o) + keeps_nothing(t)
+ keeps_nothing(w)
- keeps_nothing(o) + is_kept_by(o, q)
- keeps_nothing(o) + is_kept_by(o, result)
+ is_kept_by(q, o)
- is_kept_by(q, o) + is_kept_by(q, result)
+ is_kept_by(t, o)
- is_kept_by(t, o) + is_kept_by(t, q)
- is_kept_by(t, o) + is_kept_by(t, result)
- is_kept_by(t, o) + is_kept_in(t, o, ob_t)
- is_kept_by(t, o) + is_kept_in(t, q, ob_t)
- is_kept_by(q, o) + releases(q)
+ is_not_captured(o)
+ is_not_captured(q)
+ is_not_captured(a)
+ is_not_captured(r)
- keeps_nothing(r) + is_not_captured(r)
+ is_not_captured(t)
- is_kept_by(t, o) + is_not_captured(t)
+ is_not_captured(w)
- keeps_nothing(w) + is_not_captured(w)
+ takes_reference(q)
+ only_reads(o)
+ only_reads(q)
+ only_reads(a)
+ only_reads(r)
+ only_reads(r.p)
+ only_reads(t)
+ only_writes(o)
+ only_writes(q)
- takes_any(a) + only_writes(a)
+ only_writes(r)
- takes_any(r.p) + only_writes(r.p)
+ only_writes(w)
+ reads_and_writes(o)
+ reads_and_writes(q)
+ reads_and_writes(a)
+ reads_and_writes(r)
+ reads_and_writes(r.p)
+ may_be_null(q)
+ may_be_null(a)
+ may_be_null(r)
+ may_be_null(t)
+ may_be_null(c)
+ may_be_null(c.it)
+ may_be_null(c.data)
+ may_be_null(d)
+ may_be_null(w)
+ may_be_null(result)
+ never_null(o)
+ never_null(q)
+ never_null(a)
+ never_null(r)
+ never_null(t)
+ never_null(c)
+ never_null(c.it)
+ never_null(c.data)
+ never_null(d)
+ never_null(w)
+ never_null(result)
+ is_between(n, 0, 0)
- takes_any(k) + is_between(k, 0, 0)
+ is_between(c.number, 0, 0)
+ is_never(k, 0)
- only_writes(w) + is_between(w, 0, 0)
+ takes_any(a)
+ takes_any(n)
+ takes_any(r.p)
+ takes_any(k)
+ takes_any(t)
+ takes_any(c.number)
- only_writes(w) + takes_any(w)
- takes_any(k) + is_one_of(k, 0)
- takes_any(k) + is_boolean(k)
+ is_boolean(c.number)
+ is_always_same(result)
- points_into(result, o) + is_released_by(result, fr)
+ points_into(result, o)
- points_into(result, o) + points_into(result, q)
- points_into(result, o) + points_into(result, a)
- points_into(result, o) + points_into(result, t)
+ is_static(c.it)
- is_valid_during(c.it, c) + is_static(c.it)
- points_into(result, o) + is_static(result)
+ is_valid_during(c.it, c)
- never_fails() + is_failure(NULL)
+ never_fails()
+ is_new(c.it)
+ is_called_through(c, o)
+ is_called_until(c, o)
+ is_called_on_same_thread(c)
- is_called_until(c, o) + is_called_until(c, q)
+ is_answer_after_error(c, 0)
+ takes_any_answer(c)
+ takes_any_order(o)
+ takes_any_order(q)
+ is_always_ready(o)
+ is_always_ready(q)
+ is_between(r.a, 0, 0)
- is_called_until(c, o) + is_called_during(c)
- takes_any_answer(c) + answers_between(c, 0, 0)
+ is_finished(o)
+ is_finished(q)
+ is_true(n)
+ is_true(r.a)
+ is_true(k)
+ is_false(n)
+ is_false(r.a)
+ is_false(k)
+ is_never_after(o, fr)
+ is_never_after(o, mk)
+ is_never_after(q, fr)
+ is_never_after(q, mk)
+ is_at_most(n, n)
+ is_at_most(r.a, n)
+ is_at_most(k, n)
+ is_finite(n)
+ is_finite(c.number)
+ is_bits(n)
- is_data_for(c.data, c) + is_only_handed_back(c.data)
- is_data_for(d, c) + is_only_handed_back(d)
+ is_from(r, fr)
+ is_from(r, mk)
]]
local known, got = {}, {}
for line in EXPECTED:gmatch("[^\n]+") do
	known[line] = true
end
local wrong = 0
for _, line in ipairs(through) do
	got[line] = true
	if outside.arguments[1] == "show" then
		outside.print(line)
	elseif not known[line] then
		wrong = wrong + 1
		outside.print("gets through: " .. line)
	end
end
for line in pairs(known) do
	if not got[line] and outside.arguments[1] ~= "show" then
		wrong = wrong + 1
		outside.print("doesn't get through any more: " .. line)
	end
end
outside.print(tried .. " claims, " .. #through .. " ways to get through")
outside.exit(wrong == 0)
