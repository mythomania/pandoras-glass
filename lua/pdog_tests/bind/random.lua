-- Looks for wrong rules: makes small C libraries whose claims are true, and random programs that use them, with a LuaJIT and
-- a library that have AddressSanitizer. Whatever that reports, a rule let through. lua/pdog_tests/bind/random runs it.
--
--   luajit lua/pdog_tests/bind/run.lua random write <seed> <directory>    one.c, one.h, one.claims, and the same for two
--   luajit lua/pdog_tests/bind/run.lua random run <seed> <directory> [show]    a program for the one.so and two.so in it. show: its calls
--
-- The claims are written next to the C code that makes them true, by what docs/c.md says that they mean, and without
-- regard to what call_plan_builder.lua wants to have. Then some are left out, misspelled, or moved to another version of the library,
-- so that they aren't claims about this one. What is left is true, so whatever can be called has to be safe.
--
-- C looks at everything it can reach whenever it's called, so what is freed or changed too early is noticed at once.
local outside = ...
local mode, seed, directory = outside.arguments[1], tonumber(outside.arguments[2]), outside.arguments[3]
local is_shown = outside.arguments[4] == "show"

-- Not math.random, so that a seed gives the same everywhere.
local state = seed * 7919 + 1
local function random(n)
	state = state * 48271 % (2 ^ 31 - 1)
	return math.floor(state / 65536) % n
end
local function chance(percent)
	return random(100) < percent
end
for _ = 1, 5 do
	random(2)
end

-- Libraries ----------------------------------------------------------------------------------------------------------

local COMMON = [[
void *malloc(unsigned long); void *calloc(unsigned long, unsigned long); void free(void *);
void *memcpy(void *, const void *, unsigned long); void *memset(void *, int, unsigned long); unsigned long strlen(const char *);
int dprintf(int, const char *, ...); void abort(void);
static void die(const char *why) { dprintf(2, "C: %s\n", why); abort(); }
static volatile unsigned long seen;
static unsigned long sum(const void *p, unsigned long n)
{
	const unsigned char *b = p;
	unsigned long s = n;
	for (unsigned long i = 0; i < n; i++) s = s * 31 + b[i];
	seen += s;
	return s;
}
/* Memory of somebody else, which must not change. */
typedef struct { const void *p; unsigned long n, sum; } kept_t;
static void hold(kept_t *k, const void *p, unsigned long n) { k->p = p; k->n = n; k->sum = sum(p, n); }
static void look(const kept_t *k) { if (k->p && sum(k->p, k->n) != k->sum) die("what C keeps was changed"); }
static int depth, table[16];
static unsigned alive;
]]

local function write_library(name)
	local library = { name = name, head = {}, functions = {}, type_claims = { "needs_no_start()" }, types = {} }

	-- body: C. claims: what is true about it. lies: true for the version before, and not for this one.
	local function add(result, own, params, body, claims, lies)
		library.functions[#library.functions + 1] = { result = result, name = own, params = params, body = body, claims = claims,
			lies = lies or {} }
	end
	local function field(type, text, init, touch, stop)
		type.fields[#type.fields + 1] = text
		type.init[#type.init + 1] = init or ""
		type.touch[#type.touch + 1] = touch or ""
		type.stop[#type.stop + 1] = stop or ""
	end
	-- The body of a function whose first parameter is an object: C looks at all of it first.
	local function on(type, text)
		return ("struct %s_s *t = (void *)t_; look_%s(t); %s"):format(type.name, type.name, text)
	end
	local function self(type)
		return type.c .. " *t_"
	end

	local count = 2 + random(3)
	for index = 1, count do
		-- Both libraries have the same names for different types.
		local own = "obj" .. index
		library.types[index] = { name = own, c = own .. "_t", is_void = chance(3), is_counted = chance(60), has_order = false,
			fields = {}, init = {}, touch = {}, stop = {}, claims = {}, needs = {} }
	end
	local function handles(list)
		-- What a claim has to say of an object that the header calls void.
		for _, fn in ipairs(library.functions) do
			for _, type in ipairs(library.types) do
				if type.is_void then
					for _, param in ipairs(fn.params) do
						if param:find(type.c .. " *", 1, true) then
							fn.claims[#fn.claims + 1] = "is_handle(" .. param:match("([%w_]+)$") .. ", " .. type.c .. ")"
						end
					end
					if fn.result == type.c .. " *" then
						fn.claims[#fn.claims + 1] = "is_handle(result, " .. type.c .. ")"
					end
				end
			end
		end
		return list
	end

	local PARTS = {}
	-- Memory of the caller that the object keeps.
	function PARTS.memory(T, n)
		field(T, "kept_t memory;", nil, "look(&t->memory);", "look(&t->memory);")
		add("void", n .. "_put", { self(T), "const unsigned char *data", "unsigned length" },
			on(T, "hold(&t->memory, data, length);"),
			{ "keeps_nothing(t_)", "is_kept_by(data, t_)", "is_length_of(length, data)", "takes_any(data)" }, { "keeps_nothing(data)" })
		add("const unsigned char *", n .. "_memory", { self(T), "unsigned *length" },
			on(T, "*length = t->memory.n; return t->memory.p;"),
			{ "keeps_nothing(t_)", "keeps_nothing(length)", "is_length_at(length, result)", "is_valid_until(result, t_)",
				"only_writes(length)", "is_failure(NULL)" })
	end
	-- A copy, which moves when it's set again.
	function PARTS.copy(T, n)
		field(T, "unsigned char *copy; unsigned size;", "t->copy = calloc(1, t->size = 5);", "sum(t->copy, t->size);", "free(t->copy);")
		T.held = "t->copy"
		add("void", n .. "_set", { self(T), "const unsigned char *data", "unsigned length" },
			on(T, "unsigned char *old = t->copy; t->copy = malloc(length + !length); memcpy(t->copy, data, length); t->size = length; free(old);"),
			{ "keeps_nothing(t_)", "keeps_nothing(data)", "is_length_of(length, data)", "takes_any(data)" })
		add("const unsigned char *", n .. "_get", { self(T), "unsigned *length" }, on(T, "*length = t->size; return t->copy;"),
			{ "keeps_nothing(t_)", "keeps_nothing(length)", "is_length_at(length, result)", "is_valid_until(result, t_)",
				"only_writes(length)", "never_fails()" })
		add("void", n .. "_append", { self(T), T.c .. " *from" }, on(T, ([[struct %s_s *f = (void *)from; look_%s(f);
			unsigned char *bytes = f->copy; free(t->copy); t->size = f->size; t->copy = malloc(t->size + !t->size);
			memcpy(t->copy, bytes, t->size);]]):format(n, n)),
			{ "keeps_nothing(t_)", "keeps_nothing(from)" })
		add("int", n .. "_same", { "const " .. self(T), "const " .. T.c .. " *other" }, on(T,
			("const struct %s_s *o = (void *)other; look_%s((void *)o); return o->size == t->size;"):format(n, n)),
			{ "keeps_nothing(t_)", "keeps_nothing(other)", "is_boolean(result)", "never_fails()" })
	end
	-- What stays where it is as long as the object is there.
	function PARTS.fixed(T, n)
		field(T, "row_t rows[3];", "t->rows[1].a = 7;", "sum(t->rows, sizeof t->rows);")
		add("const row_t *", n .. "_rows", { self(T), "unsigned *count" }, on(T, "*count = 3; return t->rows;"),
			{ "keeps_nothing(t_)", "keeps_nothing(count)", "is_length_at(count, result)", "points_into(result, t_)",
				"only_writes(count)", "never_fails()" })
		add("long", n .. "_add_rows", { self(T), "const row_t *rows", "unsigned count" },
			on(T, "long s = 0; for (unsigned i = 0; i < count; i++) s += rows[i].a; t->rows[0].a = s; return s % 1000;"),
			{ "keeps_nothing(t_)", "keeps_nothing(rows)", "is_length_of(count, rows)", "never_fails()" })
	end
	-- A text, kept or static.
	function PARTS.text(T, n)
		field(T, "const char *text; kept_t letters;", 't->text = "none";', "look(&t->letters); sum(t->text, strlen(t->text) + 1);",
			"look(&t->letters);")
		add("void", n .. "_name", { self(T), "const char *text" },
			on(T, "t->text = text; hold(&t->letters, text, strlen(text) + 1);"),
			{ "keeps_nothing(t_)", "is_string(text)", "is_kept_by(text, t_)", "takes_any(text)" }, { "keeps_nothing(text)" })
		add("const char *", n .. "_text", { self(T) }, on(T, "return t->text;"),
			{ "keeps_nothing(t_)", "is_string(result)", "is_valid_until(result, t_)", "never_fails()" })
		add("const char *", n .. "_kind", { self(T) }, on(T, ('return "%s";'):format(n)),
			{ "keeps_nothing(t_)", "is_string(result)", "is_static(result)", "never_fails()" })
	end
	-- Objects that the object keeps, with a reference of its own or without.
	function PARTS.kids(T, n)
		local U = library.types[random(#library.types) + 1]
		local refers = U.is_counted and chance(50)
		field(T, ("struct %s_s *kids[4]; unsigned kid_count;"):format(U.name), nil,
			("for (unsigned i = 0; i < t->kid_count; i++) look_%s(t->kids[i]);"):format(U.name),
			("for (unsigned i = 0; i < t->kid_count; i++) { look_%s(t->kids[i]); %s }"):format(U.name,
				refers and ("drop_%s(t->kids[i]);"):format(U.name) or ""))
		add("int", n .. "_add", { self(T), U.c .. " *kid" }, on(T, ([[struct %s_s *k = (void *)kid; look_%s(k);
			if (t->kid_count == 4) return 0; t->kids[t->kid_count++] = k; %s return 1;]]):format(U.name, U.name,
			refers and "k->references++;" or "")),
			{ "keeps_nothing(t_)", "is_kept_by(kid, t_)", "is_failure(0)", refers and "takes_reference(kid)" or nil })
		add(U.c .. " *", n .. "_kid", { self(T), "unsigned index" }, on(T, "return index < t->kid_count ? (void *)t->kids[index] : 0;"),
			{ "keeps_nothing(t_)", "takes_any(index)", "points_into(result, t_)", "is_failure(NULL)" })
		for index = 0, 3 do
			T.needs[#T.needs + 1] = ("t->kid_count > %d ? held_%s(t->kids[%d]) : 0"):format(index, U.name, index)
		end
		if refers then
			-- The caller's reference to a kid, or a new object that uses this one.
			U.needs[#U.needs + 1] = ("t->base_%s ? held_%s(t->base_%s) : 0"):format(n, n, n)
			field(U, ("struct %s_s *base_%s;"):format(n, n), nil, ("if (t->base_%s) look_%s(t->base_%s);"):format(n, n, n))
			add(U.c .. " *", n .. "_lend", { self(T) }, on(T, ([[
				if (t->kid_count) { t->kids[0]->references++; return (void *)t->kids[0]; }
				struct %s_s *u = make_%s(); u->base_%s = t; return (void *)u;]]):format(U.name, U.name, n)),
				{ "keeps_nothing(result)" and "is_kept_by(t_, result)", "is_released_by(result, " .. U.name .. "_free)",
					"is_new_or_kept_by(result, t_)", "never_fails()" })
		end
	end
	-- A new object that uses this one.
	function PARTS.views(T, n)
		local U = library.types[random(#library.types) + 1]
		U.needs[#U.needs + 1] = ("t->whole_%s ? held_%s(t->whole_%s) : 0"):format(n, n, n)
		field(U, ("struct %s_s *whole_%s;"):format(n, n), nil, ("if (t->whole_%s) look_%s(t->whole_%s);"):format(n, n, n),
			("if (t->whole_%s) look_%s(t->whole_%s);"):format(n, n, n))
		add(U.c .. " *", n .. "_view", { self(T) }, on(T, ("struct %s_s *u = make_%s(); u->whole_%s = t; return (void *)u;"):format(
			U.name, U.name, n)),
			{ "is_kept_by(t_, result)", "is_new(result)", "is_released_by(result, " .. U.name .. "_free)", "never_fails()" })
	end
	-- An object inside of the object, which knows where it is.
	function PARTS.inner(T, n)
		local own = n .. "_part"
		library.head[#library.head + 1] = ("typedef struct %s_s %s_t;"):format(own, own)
		library.forward = (library.forward or "") .. ("struct %s_s { struct %s_s *whole; unsigned char *bytes; unsigned size; kept_t memory; };\n"
			.. "static void look_%s(struct %s_s *p) { sum(p->bytes, p->size); look(&p->memory); }\n"):format(own, n, own, own)
		field(T, ("struct %s_s *part;"):format(own),
			("t->part = calloc(1, sizeof *t->part); t->part->whole = t; t->part->bytes = calloc(1, t->part->size = 9);"),
			("look_%s(t->part);"):format(own), "free(t->part->bytes); free(t->part);")
		library.type_claims[#library.type_claims + 1] = "takes_any_order(" .. own .. "_t)"
		add(own .. "_t *", n .. "_inner", { self(T) }, on(T, "return t->part;"),
			{ "keeps_nothing(t_)", "points_into(result, t_)", "never_fails()" })
		add(T.c .. " *", own .. "_whole", { own .. "_t *p" }, ("look_%s(p); return (void *)p->whole;"):format(own),
			{ "keeps_nothing(p)", "points_into(result, p)", "never_fails()" })
		add("void", own .. "_put", { own .. "_t *p", "const unsigned char *data", "unsigned length" },
			("look_%s(p); hold(&p->memory, data, length);"):format(own),
			{ "keeps_nothing(p)", "is_kept_by(data, p)", "is_length_of(length, data)", "takes_any(data)" })
		-- Changes the object that it's in.
		add("void", own .. "_stir", { own .. "_t *p" }, ("look_%s(p); stir_%s(p->whole);"):format(own, n), { "keeps_nothing(p)" })
		-- Ends a part: true, but only for those that are the caller's, which none is.
		add("void", own .. "_free", { own .. "_t *p" }, "free(p->bytes); free(p);", { "releases(p)" })
		add("void", n .. "_replace", { self(T), "const " .. own .. "_t *by" }, on(T, ([[look_%s((void *)by); unsigned char *bytes = by->bytes;
			free(t->part->bytes); t->part->bytes = malloc(by->size); memcpy(t->part->bytes, bytes, t->part->size = by->size);]]):format(own)),
			{ "keeps_nothing(t_)", "keeps_nothing(by)" })
	end
	-- A number in the object that is an index into a table.
	function PARTS.index(T, n)
		field(T, "int index; int *places;", "t->places = calloc(8, 4);", "seen += t->places[t->index];", "free(t->places);")
		add("void", n .. "_select", { self(T), "int index" }, on(T, "t->index = index;"),
			{ "keeps_nothing(t_)", "is_between(index, 0, 7)" }, { "takes_any(index)" })
		add("int", n .. "_look", { self(T), "const int *indexes", "unsigned count" }, on(T,
			"int s = 0; for (unsigned i = 0; i < count; i++) s += t->places[indexes[i]]; return s;"),
			{ "keeps_nothing(t_)", "keeps_nothing(indexes)", "is_length_of(count, indexes)", "never_fails()" }, { "takes_any(indexes)" })
		add("int", n .. "_choose", { self(T), "choice_t choice" }, on(T, "return t->places[choice * 7];"),
			{ "keeps_nothing(t_)", "is_one_of(choice, CHOICE_A, CHOICE_B)", "never_fails()" }, { "takes_any(choice)" })
	end
	-- Structs with addresses, and what C writes into structs.
	function PARTS.structs(T, n)
		field(T, "kept_t slices[2]; int *cells;", "t->cells = calloc(16, 4);", "look(&t->slices[0]); look(&t->slices[1]);",
			"look(&t->slices[0]); look(&t->slices[1]); free(t->cells);")
		local read = "for (unsigned i = 0; i < count; i++) { sum(slices[i].bytes, slices[i].size); seen += t->cells[slices[i].index]; }"
		add("void", n .. "_read", { self(T), "const slice_t *slices", "unsigned count" }, on(T, read),
			{ "keeps_nothing(t_)", "keeps_nothing(slices)", "keeps_nothing(slices.bytes)", "is_length_of(count, slices)",
				"takes_any(slices.bytes)" })
		add("void", n .. "_hold", { self(T), "const slice_t *slices", "unsigned count" }, on(T, read
			.. " for (unsigned i = 0; i < count && i < 2; i++) hold(&t->slices[i], slices[i].bytes, slices[i].size);"),
			{ "keeps_nothing(t_)", "keeps_nothing(slices)", "is_kept_by(slices.bytes, t_)", "is_length_of(count, slices)",
				"takes_any(slices.bytes)" })
		add("void", n .. "_find", { self(T), "range_t *range" }, on(T, "range->from = 1000; range->index = -5;"),
			{ "keeps_nothing(t_)", "keeps_nothing(range)", "is_one(range)", "only_writes(range)" })
		add("int", n .. "_use", { self(T), "const range_t *range" }, on(T, "return t->cells[range->index] + (range->from != 0);"),
			{ "keeps_nothing(t_)", "keeps_nothing(range)", "is_one(range)", "only_reads(range)", "never_fails()" })
	end
	-- Callbacks that the object keeps.
	function PARTS.callbacks(T, n)
		local at = random(#library.types) + 1
		local U = library.types[at]
		-- The other objects are made together with this one, so they are of a later type.
		local is_new = U.name <= n or chance(70)
		library.head[#library.head + 1] = ("typedef int (*%s_call_t)(%s *it, unsigned number, void *data);"):format(n, U.c)
		field(U, ("struct %s_s *source_%s;"):format(n, n), nil, ("if (t->source_%s) look_%s(t->source_%s);"):format(n, n, n))
		-- What ends first comes first.
		local first = #T.fields + 1
		field(T, "int is_last;", ("last_%s = t;"):format(n))
		field(T, ("%s_call_t call; void *data; unsigned char *busy; struct %s_s *shown;"):format(n, U.name),
			"t->busy = calloc(1, 6);" .. (is_new and "" or ("t->shown = make_%s();"):format(U.name)), "sum(t->busy, 6);",
			"free(t->busy);" .. (is_new and "" or (" drop_%s(t->shown);"):format(U.name)))
		local show = is_new and ("struct %s_s *u = make_%s(); u->source_%s = t;"):format(U.name, U.name, n)
			or ("struct %s_s *u = t->shown;"):format(U.name)
		local is_safe, is_through = chance(90), chance(50)
		-- While it runs, C holds an address that anything that changes the object makes invalid.
		local run = ([[if (t->call && depth < 6) { depth++; %s unsigned char *busy = t->busy, *needed[12]; for (int i = 0; i < 12; i++) needed[i] = deep_%s(t, i);
			int r = t->call((void *)u, 3, t->data); seen += table[r%s]; sum(busy, 6); for (int i = 0; i < 12; i++) if (needed[i]) sum(needed[i], 1); look_%s(t); look_%s(u); %s depth--; }]]):format(show, n, is_safe and " & 15" or "", n, U.name,
			is_new and ("drop_%s(u);"):format(U.name) or "")
		add("void", n .. "_on", { self(T), n .. "_call_t call", "void *data" }, on(T, "t->call = call; t->data = data;"),
			{ "keeps_nothing(t_)", "is_called_until(call, t_)", "is_data_for(data, call)", "is_data_for(call.data, call)",
				is_safe and "takes_any_answer(call)" or nil, "is_answer_after_error(call, 0)", "is_valid_during(call.it, call)",
				is_new and "is_new(call.it)" or nil,
				is_through and "is_called_through(call, t_)" or nil })
		library.functions[#library.functions].is_basic = true
		add("void", n .. "_run", { self(T) }, on(T, run), { "keeps_nothing(t_)" })
		add("void", n .. "_reset", { self(T) }, on(T, "free(t->busy); t->busy = calloc(1, 6);"), { "keeps_nothing(t_)" })
		T.held = T.held or "t->busy"
		T.stir = "free(t->busy); t->busy = calloc(1, 6);"
		library.global = (library.global or "") .. ("static struct %s_s *last_%s;\n"):format(n, n)
		T.stop[first] = ("if (last_%s == t) last_%s = 0; %s"):format(n, n, chance(30) and run:gsub("u%->source_[%w_]+ = t;", "") or "")
		-- Unless something says otherwise, any function may call back.
		if not is_through then
			add("void", library.name .. "_" .. n .. "_work", { "unsigned rounds" },
				("struct %s_s *t = last_%s; seen += rounds; if (t) { %s }"):format(n, n, run), { "takes_any(rounds)" })
		end
	end
	-- What another function has to prepare. No claim says that any order is right.
	function PARTS.order(T, n)
		T.has_order = true
		field(T, "int *work;", nil, nil, "free(t->work);")
		add("void", n .. "_start", { self(T) }, on(T, "if (!t->work) t->work = calloc(1, 4);"),
			{ "keeps_nothing(t_)" })
		-- True for this version, or for the one before.
		local ready, was = ("is_ready_after(t_, %s_start)"):format(n), chance(50)
		add("int", n .. "_work", { self(T) }, on(T, "return *t->work;"),
			{ "keeps_nothing(t_)", "never_fails()", was and ready or nil }, { not was and ready or nil })
	end
	-- A number that stands for an object, and that belongs to this one.
	function PARTS.id(T, n)
		field(T, "int id;", "t->id = take_id();", "use_id(t->id);", "end_id(t->id);")
		add("int", n .. "_id", { self(T) }, on(T, "return t->id;"),
			{ "keeps_nothing(t_)", "is_handle(result, Id)", "never_fails()", chance(60) and "points_into(result, t_)" or nil })
	end
	-- Ends the object, and says how that went.
	function PARTS.finish(T, n)
		add("int", n .. "_finish", { self(T) }, on(T, ("drop_%s(t); return 0;"):format(n)),
			{ "releases(t_)", chance(70) and "never_fails()" or "is_failure_below(0)" })
		-- An object is ended by what the function that gave it says.
		if chance(50) then
			T.new.claims[1] = "is_released_by(result, " .. n .. "_finish)"
		end
	end

	local names = {}
	for name_ in pairs(PARTS) do
		names[#names + 1] = name_
	end
	table.sort(names)
	for _, T in ipairs(library.types) do
		local n = T.name
		add(T.c .. " *", n .. "_new", {}, ("return (void *)make_%s();"):format(n),
			{ "is_released_by(result, " .. n .. "_free)", "is_new(result)", "never_fails()" })
		T.new = library.functions[#library.functions]
		T.new.is_basic = true
		add("void", n .. "_free", { self(T) }, on(T, ("drop_%s(t);"):format(n)), { "releases(t_)" })
		library.functions[#library.functions].is_basic = true
		-- One that the library has itself, and gives to whoever asks.
		if T.is_counted and chance(40) then
			library.global = (library.global or "") .. ("static struct %s_s *main_%s;\n"):format(n, n)
			add(T.c .. " *", n .. "_main", {}, ("if (!main_%s) main_%s = make_%s(); main_%s->references++; look_%s(main_%s); return (void *)main_%s;")
				:format(n, n, n, n, n, n, n), { "is_released_by(result, " .. n .. "_free)", "never_fails()" })
		end
		if T.is_counted then
			add(T.c .. " *", n .. "_share", { self(T) }, on(T, "t->references++; return t_;"),
				{ "keeps_nothing(t_)", "is_released_by(result, " .. n .. "_free)", "never_fails()" })
		end
		for _, part in ipairs(names) do
			if chance(part == "order" and 10 or part == "callbacks" and 70 or 45) then
				PARTS[part](T, n)
			end
		end
	end
	-- Functions without objects.
	add("void", name .. "_pack", { "const unsigned *from", "unsigned *to", "unsigned long size" },
		"for (unsigned long i = 0; i < size / 4; i++) seen += from[i]; for (unsigned long i = 0; i < size; i++) to[i] = 1;",
		{ "is_size_of(size, from)", "is_length_of(size, to)", "keeps_nothing(from)", "keeps_nothing(to)", "takes_any(from)",
			"takes_any(to)" })
	add("void", name .. "_copy", { "unsigned char *to", "const unsigned char *from", "unsigned long size" },
		"memcpy(to, from, size);", { "is_length_of(size, from)", "is_length_of(size, to)", "keeps_nothing(from)", "keeps_nothing(to)",
			"takes_any(from)", "only_writes(to)" })
	add("void", name .. "_fill", { "unsigned char *to", "unsigned *size" },
		"if (*size > 3) *size = 3; for (unsigned i = 0; i < *size; i++) to[i] = 9;",
		{ "is_length_at(size, to)", "keeps_nothing(to)", "keeps_nothing(size)", "only_writes(to)", "reads_and_writes(size)" })
	add("void", name .. "_small", { "pair *it" }, "it->bytes[3] = 1;", { "is_one(it)", "keeps_nothing(it)", "only_writes(it)" })
	add("void", name .. "_large", { "struct pair *it" }, "for (int i = 0; i < 640; i++) it->bytes[i] = 1;",
		{ "is_one(it)", "keeps_nothing(it)", "only_writes(it)" })
	add("int", name .. "_id_new", {}, "return take_id();", { "is_handle(result, Id)", "is_released_by(result, " .. name .. "_id_free)",
		"is_new(result)", "is_failure(-1)" })
	add("int", name .. "_id_get", { "int id" }, "return use_id(id);", { "is_handle(id, Id)", "keeps_nothing(id)",
		"never_writes_to(id)", "never_fails()" })
	add("void", name .. "_id_free", { "int id" }, "end_id(id);", { "is_handle(id, Id)", "releases(id)" })
	-- Writes files. If a program loads this library again, the claims are what it wrote.
	add("void", name .. "_write", {}, ([[int fd = open("%s/%s.claims", 1 | 512); write(fd, lies, sizeof lies - 1); close(fd);]]):format(
		directory, name), {})
	add("void", name .. "_late", { "const unsigned char *data", "unsigned length" }, "sum(data, length + 100000);",
		{ "keeps_nothing(data)", "takes_any(data)" })
	handles()
	for _, T in ipairs(library.types) do
		if not T.has_order or chance(50) then
			library.type_claims[#library.type_claims + 1] = (T.has_order and "needs_order(" or "takes_any_order(") .. T.c .. ")"
		end
	end
	for _, claim in ipairs({ "is_length_of(slice_t.size, slice_t.bytes)", "is_between(slice_t.index, 0, 15)", "takes_any(row_t)",
		"takes_any(range_t.from)", "is_between(range_t.index, 0, 15)" }) do
		library.type_claims[#library.type_claims + 1] = claim
	end
	return library
end

local HEADER = [[
typedef struct { int a; float b; } row_t;
typedef struct { const unsigned char *bytes; unsigned long size; int index; } slice_t;
typedef struct { unsigned from; int index; } range_t;
typedef enum { CHOICE_A, CHOICE_B, CHOICE_LAST = 1000000 } choice_t;
/* Two types: C has names of their own for structs. */
typedef struct { unsigned char bytes[4]; } pair;
struct pair { unsigned char bytes[640]; };
]]
local IDS = [[
/* The first that is free, as with descriptors. An id that ended leads to freed memory. */
static int *ids[1000]; static char is_used[1000];
static int take_id(void) { for (int i = 0; i < 1000; i++) if (!is_used[i]) { is_used[i] = 1; ids[i] = calloc(1, 4); return i; } die("too many ids"); return -1; }
static int use_id(int i) { if (i < 0 || i > 999 || !ids[i]) die("no such id"); return *ids[i]; }
static void end_id(int i) { use_id(i); free(ids[i]); is_used[i] = 0; }
int open(const char *, int, ...); long write(int, const void *, unsigned long); int close(int);
]]

local function header_of(fn)
	return ("%s%s%s(%s)"):format(fn.result, fn.result:find("%*$") and "" or " ", fn.name, #fn.params > 0 and table.concat(fn.params, ", ") or "void")
end

local function write_claims(library, is_false)
	local lines = {}
	local function say(text)
		lines[#lines + 1] = "--: " .. text
	end
	local current, before = library.name .. " 1", library.name .. " 0"
	for _, claim in ipairs(library.type_claims) do
		if not chance(2) then
			say(claim)
			say(("  documented(%q, %q)"):format(current, "h"))
		end
	end
	for _, fn in ipairs(library.functions) do
		local names = {}
		for index, param in ipairs(fn.params) do
			names[index] = param:match("([%w_]+)$")
		end
		say(("function c.%s(%s)"):format(fn.name, table.concat(names, ", ")))
		-- Most functions keep all that is known about them. The others lose some.
		local is_partial = chance(fn.is_basic and 3 or 20)
		local order = {}
		for index = 1, 14 do
			if fn.claims[index] then
				table.insert(order, random(#order + 1) + 1, fn.claims[index])
			end
		end
		-- What was true of the version before, instead of what is now.
		local lies = {}
		for _, lie in ipairs(fn.lies) do
			lies[#lies + 1] = chance(40) and lie or nil
		end
		for _, claim in ipairs(order) do
			for _, lie in ipairs(lies) do
				local word, about = claim:match("^([%w_]+)%(([%w_.]+)")
				if about == lie:match("%(([%w_.]+)") and (word == "is_between" or word == "is_one_of" or word == "is_kept_by") then
					claim = ""
				end
			end
			if claim == "" then
				continue
			end
			local how = is_partial and random(12) or 99
			if how == 0 then
				claim = nil
			elseif how == 1 then
				claim = claim:gsub("^%w+", "%0x")
			elseif how == 2 then
				claim = claim:gsub("%(([%a_][%w_]*)", "(%1x")
			elseif how == 3 then
				claim = claim:gsub("([%w_])%)$", "%1, more)")
			end
			if claim then
				say("  " .. claim)
				say(("    %s(%q, %q)"):format(how == 4 and "seen_in_code" or "documented", how == 4 and before or current, "c"))
			end
		end
		for _, lie in ipairs(lies) do
			say("  " .. lie)
			say(("    seen_in_code(%q, %q)"):format(before, "c"))
		end
		if is_false and fn.name == library.name .. "_late" then
			say("  is_length_of(length, data)")
			say(("    documented(%q, %q)"):format(current, "c"))
		end
		say("end")
	end
	return table.concat(lines, "\n") .. "\n"
end

-- An object whose fields can be read, with unions in unions, lists and other structs. What of each union is there depends on
-- a tag beside it. C fills all of it anew: numbers with 4242, texts with "good", and what no tag stands for with an address that
-- leads nowhere.
--   returns its declarations, its code, its claims, and lines "field <name> <what is there, or any>"
local function write_box(name)
	local head, code, claims, names = {}, {}, {}, {}
	local count = 0
	local function say(claim)
		-- Without some, or with a word that nobody knows. What is left is true.
		local lost = random(25)
		if lost ~= 0 then
			claims[#claims + 1] = "--: " .. (lost == 1 and claim:gsub("^%w+", "%0x") or claim)
			claims[#claims + 1] = ("--:   documented(%q, %q)"):format(name .. " 1", "h")
		end
		return lost > 1
	end
	-- One struct: how it's declared, what fills and empties one at `t`, and its fields by path.
	local function a_struct(depth)
		count = count + 1
		local own = name .. "_box" .. (count > 1 and count or "") .. "_t"
		-- `was`: what C goes by, as Lua may write a tag that no claim is about.
		local lines, fill, drop, paths = {}, {}, {}, {}
		local function a_path(path, what, is_ours)
			paths[#paths + 1] = { path = path, what = what, is_ours = is_ours }
		end
		if count == 1 then
			lines[1] = "int references;"
		end
		-- Bytes whose length two numbers say, or that are always as many. The last of them is a "z". `kept`: what C goes by.
		if chance(50) then
			local less, other = random(3), random(2)
			lines[#lines + 1] = ("%s line[2]; %s rows; int kept; unsigned char *data[2];"):format(({ "int", "short", "unsigned char" })[random(3) + 1],
				({ "int", "signed char", "unsigned" })[random(3) + 1])
			say(("has_length_times(%s.data.%d, %s.line.%d, %s.rows, %d)"):format(own, other, own, other, own, less))
			say(("has_length(%s.data.%d, 16)"):format(own, 1 - other))
			-- Below 0, it's still an address with bytes, and it would be more of them.
			fill[#fill + 1] = ("t->line[%d] = rnd(6) + %d - (rnd(8) == 0 ? 90 : 0); t->line[%d] = 77; t->rows = rnd(6) + %d - (rnd(8) == 0 ? 90 : 0);")
				:format(other, less, 1 - other, less)
			fill[#fill + 1] = ("t->kept = (t->line[%d] - %d) * ((int)t->rows - %d); if (t->line[%d] < %d || (int)t->rows < %d) t->kept = 0; t->data[%d] = rnd(6) ? bytes_(t->kept) : 0; t->data[%d] = rnd(6) ? bytes_(16) : 0;")
				:format(other, less, less, other, less, less, other, 1 - other)
			drop[#drop + 1] = ("wipe(t->data[%d], t->kept); wipe(t->data[%d], 16);"):format(other, 1 - other)
			a_path("data." .. other, "bytes")
			a_path("data." .. 1 - other, "bytes")
			a_path("line." .. other, "any", true)
			a_path("rows", "any", true)
		end
		for part = 1, count == 1 and 2 or 1 do
			local tag, group = "tag" .. part, chance(50) and "u" .. part or ""
			local before = group ~= "" and group .. "." or ""
			lines[#lines + 1] = ("%s %s; int was%d; union {"):format(({ "int", "short", "unsigned char", "unsigned" })[random(4) + 1], tag, part)
			fill[#fill + 1] = ("t->%s = t->was%d = rnd(6); switch (t->was%d) {"):format(tag, part, part)
			drop[#drop + 1] = ("switch (t->was%d) {"):format(part)
			a_path(tag, "any", true)
			-- So that something wrong is there for all other tags.
			lines[#lines + 1] = ("unsigned long wild%d[4];"):format(part)
			local values = { 0, 1, 2, 3, 4, 5 }
			for member = 1, 2 + random(3) do
				local mine, others = {}, {}
				for _ = 1, 1 + (member == 1 and random(2) or 0) do
					mine[#mine + 1] = table.remove(values, random(#values) + 1)
				end
				for value = 0, 5 do
					if value ~= mine[1] and value ~= mine[2] then
						others[#others + 1] = value
					end
				end
				local field_name = ("m%d%d"):format(part, member)
				local path, at = before .. field_name, "t->" .. before .. field_name
				-- What a claim can name: the member, or an address inside of it.
				local function only(what)
					return say(chance(60) and ("is_only_for(%s.%s, %s.%s, %s)"):format(own, what, own, tag, table.concat(mine, ", "))
						or ("is_never_for(%s.%s, %s.%s, %s)"):format(own, what, own, tag, table.concat(others, ", ")))
				end
				local kind = random(depth > 0 and 5 or 2)
				local filled, dropped = "", ""
				if kind == 0 then
					lines[#lines + 1] = ("int %s;"):format(field_name)
					local is_said, is_set = only(path), count == 1 and chance(40)
					a_path(path, is_said and not is_set and "4242" or "any", is_set)
					filled = at .. " = 4242;"
				elseif kind == 1 then
					lines[#lines + 1] = ("const char *%s;"):format(field_name)
					only(path)
					say(("is_string(%s.%s)"):format(own, path))
					a_path(path, "good")
					filled = ('%s = rnd(5) ? strcpy_(malloc(5), "good") : 0;'):format(at)
					dropped = ("wipe((void *)%s, 5);"):format(at)
				else
					local inner = a_struct(depth - 1)
					local is_known = true
					if kind == 2 then
						lines[#lines + 1] = ("%s *%s;"):format(inner.own, field_name)
						only(path)
						say(("is_one(%s.%s)"):format(own, path))
						filled = ("%s = rnd(5) ? calloc(1, sizeof *%s) : 0; if (%s) fill_%s(%s);"):format(at, at, at, inner.own, at)
						dropped = ("if (%s) drop_%s(%s); wipe(%s, sizeof *%s);"):format(at, inner.own, at, at, at)
					elseif kind == 3 then
						lines[#lines + 1] = ("struct { unsigned char n; %s *list; } %s;"):format(inner.own, field_name)
						only(path .. (chance(50) and ".list" or ""))
						say(("is_length_of(%s.%s.n, %s.%s.list)"):format(own, path, own, path))
						a_path(path .. ".n", "any")
						path = path .. ".list"
						filled = ("%s.n = rnd(4); %s.list = rnd(5) ? calloc(4, sizeof *%s.list) : 0; for (int i = 0; %s.list && i < %s.n; i++) fill_%s(&%s.list[i]);")
							:format(at, at, at, at, at, inner.own, at)
						dropped = ("for (int i = 0; %s.list && i < %s.n; i++) drop_%s(&%s.list[i]); wipe(%s.list, 4 * sizeof *%s.list);")
							:format(at, at, inner.own, at, at, at)
					else
						lines[#lines + 1] = ("%s %s;"):format(inner.own, field_name)
						-- Without that claim, a number in it is still one, but nobody knows which.
						is_known = only(path)
						filled = ("fill_%s(&%s);"):format(inner.own, at)
						dropped = ("drop_%s(&%s);"):format(inner.own, at)
					end
					for _, one in ipairs(inner.paths) do
						a_path(path .. "." .. one.path, is_known and one.what or "any", kind == 4 and one.is_ours)
					end
				end
				for _, value in ipairs(mine) do
					fill[#fill + 1] = ("case %d: %s break;"):format(value, filled)
					drop[#drop + 1] = ("case %d: %s break;"):format(value, dropped)
				end
			end
			lines[#lines + 1] = ("} %s;"):format(group)
			fill[#fill + 1] = "}"
			drop[#drop + 1] = ("} for (int i = 0; i < 4; i++) t->%swild%d[i] = 0x4141414141414141;"):format(before, part)
		end
		head[#head + 1] = ("typedef struct { %s } %s;"):format(table.concat(lines, " "), own)
		code[#code + 1] = ("static void drop_%s(%s *t) { %s }"):format(own, own, table.concat(drop, " "))
		code[#code + 1] = ("static void fill_%s(%s *t) { memset(t, 0x41, sizeof *t); %s }"):format(own, own, table.concat(fill, " "))
		return { own = own, paths = paths }
	end
	local box = a_struct(2)
	claims[#claims + 1] = ("--: takes_any_order(%s)\n--:   documented(%q, \"h\")"):format(box.own, name .. " 1")
	local own, lines = name .. "_box", {}
	head[#head + 1] = ("%s *%s_new(void);\nvoid %s_fill(%s *t_);\nvoid %s_drop(%s *t_);"):format(box.own, own, own, box.own, own, box.own)
	code[#code + 1] = ([[
%s *%s_new(void) { %s *t = calloc(1, sizeof *t); fill_%s(t); t->references = 1; alive++; return t; }
static void look_box(%s *t) { if (t->references != 1) die("a box that ended"); }
void %s_fill(%s *t) { look_box(t); drop_%s(t); fill_%s(t); t->references = 1; }
void %s_drop(%s *t) { look_box(t); drop_%s(t); t->references = 0; free(t); alive--; }]]):format(box.own, own, box.own, box.own, box.own, own,
		box.own, box.own, box.own, own, box.own, box.own)
	for _, one in ipairs({ { "new()", "is_handle(result, " .. box.own .. ")", "is_new(result)", ("is_released_by(result, %s_drop)"):format(own),
		"never_fails()" }, { "fill(t_)", "keeps_nothing(t_)" }, { "drop(t_)", "releases(t_)" } }) do
		claims[#claims + 1] = ("--: function c.%s_%s\n--:   from(%q, \"c\")"):format(own, one[1], name .. " 1")
		for index = 2, #one do
			claims[#claims + 1] = "--:   " .. one[index]
		end
		claims[#claims + 1] = "--: end"
	end
	for _, one in ipairs(box.paths) do
		lines[#lines + 1] = ("field %s.%s %s"):format(box.own, one.path, one.what)
		if one.is_ours then
			local setter = one.path:gsub("[^.]+$", "set_%0")
			lines[#lines + 1] = ("field %s.%s any"):format(box.own, setter)
			claims[#claims + 1] = ("--: function c.%s.%s(t_, value)\n--:   from(%q, \"c\")\n--:   takes_any(value)\n--: end")
				:format(box.own, setter, name .. " 1")
		end
	end
	return table.concat(head, "\n") .. "\n", table.concat(code, "\n") .. "\n", table.concat(claims, "\n") .. "\n", table.concat(lines, "\n") .. "\n"
end
local BOXES = [[
static int rnd(int n) { static unsigned state = 1; state = state * 1103515245 + 12345; return (state >> 16) % n; }
static char *strcpy_(char *to, const char *from) { memcpy(to, from, 5); return to; }
static unsigned char *bytes_(unsigned long n) { unsigned char *p = malloc(n); memset(p, 'm', n); if (n) p[n - 1] = 'z'; return p; }
/* So that nobody can take it for what was there. */
static void wipe(void *p, unsigned long n) { if (p) { memset(p, 0x41, n); free(p); } }
]]

local function write_all(name)
	local library = write_library(name)
	local head, code = { HEADER }, { ('#include "%s.h"\n'):format(name) .. COMMON .. IDS }
	for _, T in ipairs(library.types) do
		head[#head + 1] = T.is_void and ("typedef void %s;"):format(T.c) or ("typedef struct %s_s %s;"):format(T.name, T.c)
	end
	for _, line in ipairs(library.head) do
		head[#head + 1] = line
	end
	local box_head, box_code, box_claims, box_fields = write_box(name)
	head[#head + 1] = box_head
	for _, fn in ipairs(library.functions) do
		head[#head + 1] = header_of(fn) .. ";"
	end
	outside.write(directory .. "/" .. name .. ".h", table.concat(head, "\n") .. "\n")
	for _, T in ipairs(library.types) do
		code[#code + 1] = ("struct %s_s; static void look_%s(struct %s_s *); static void drop_%s(struct %s_s *); static struct %s_s *make_%s(void); static void stir_%s(struct %s_s *);"
			.. " static unsigned char *held_%s(struct %s_s *), *deep_%s(struct %s_s *, int);"):format(T.name, T.name, T.name, T.name, T.name, T.name, T.name, T.name, T.name, T.name, T.name, T.name, T.name)
	end
	code[#code + 1] = library.forward or ""
	code[#code + 1] = BOXES .. box_code
	outside.write(directory .. "/" .. name .. ".fields", box_fields)
	code[#code + 1] = library.global or ""
	for _, T in ipairs(library.types) do
		code[#code + 1] = ("struct %s_s { int references; %s };"):format(T.name, table.concat(T.fields, " "))
	end
	for _, T in ipairs(library.types) do
		local n = T.name
		-- An object can be reached in many ways, so C doesn't go deep.
		code[#code + 1] = ("static void look_%s(struct %s_s *t) { static int deep; if (t->references < 1) die(\"an object that ended\");"
			.. " if (deep > 2) return; deep++; %s deep--; }"):format(n, n, table.concat(T.touch, " "))
		code[#code + 1] = ("static struct %s_s *make_%s(void) { struct %s_s *t = calloc(1, sizeof *t); t->references = 1; alive++; %s return t; }")
			:format(n, n, n, table.concat(T.init, " "))
		code[#code + 1] = ("static void drop_%s(struct %s_s *t) { if (t->references > 1) { t->references--; return; } { %s } t->references = 0; free(t); alive--; }")
			:format(n, n, table.concat(T.stop, " } { "))
	end
	for _, T in ipairs(library.types) do
		code[#code + 1] = ("static void stir_%s(struct %s_s *t) { %s }"):format(T.name, T.name, T.stir or "")
		local needs = {}
		for index, need in ipairs(T.needs) do
			needs[index] = (" case %d: return %s;"):format(index - 1, need)
		end
		-- What changes to it move, and the same of the objects that it needs.
		code[#code + 1] = ("static unsigned char *held_%s(struct %s_s *t) { return %s; }"):format(T.name, T.name, T.held or "0")
		code[#code + 1] = ("static unsigned char *deep_%s(struct %s_s *t, int i) { switch (i) {%s} return 0; }"):format(T.name, T.name,
			table.concat(needs))
	end
	local before = state
	local lies = write_claims(library, true)
	state = before
	code[#code + 1] = ("static const char lies[] = %s;"):format(("%q"):format(lies):gsub("\\\n", "\\n"))
	for _, fn in ipairs(library.functions) do
		code[#code + 1] = ("%s { %s }"):format(header_of(fn), fn.body)
	end
	code[#code + 1] = ("unsigned %s_alive(void) { return alive; }"):format(name)
	outside.write(directory .. "/" .. name .. ".c", table.concat(code, "\n") .. "\n")
	outside.write(directory .. "/" .. name .. ".claims", write_claims(library, false) .. box_claims)
end

if mode == "write" then
	write_all("one")
	write_all("two")
	return
end

-- Programs -----------------------------------------------------------------------------------------------------------

local given = outside.for_bind()
given.provided["libasan.so.8"], given.provided["libc.so.6"] = true, true
local bind = require("bind.bind")(given)
local collectgarbage = outside.collectgarbage

-- What is there, by the name of its type, whichever library it's from.
local handles, memories, callables, layouts = {}, {}, {}, {}
-- Those that take callbacks, or call them for sure. Else too few of them would run.
local calling = {}
-- Those that move memory which C may hold an address of, if they are called inside of a callback.
local moving = {}
local entries, new = {}, {}
local succeeded, refused, called, whys = 0, 0, {}, {}

local function load(name, names)
	local entry = entries[name]
	local functions, more = bind.load(entry, names, directory .. "/" .. name .. ".so")
	return functions, more
end

for _, name in ipairs({ "one", "two" }) do
	local path = directory .. "/" .. name
	local entry = { name = name, version = name .. " 1", headers = { name .. ".h" }, directories = { directory .. "/" }, defines = {},
		claims = { path .. ".claims" }, root = "", kept = "",
		builds = { [outside.platform] = { [bind.core.digest(path .. ".so")] = name .. " 1" } } }
	entries[name] = entry
	local library, trouble = bind.library(entry)
	if not library then
		error(trouble[1].message, 0)
	end
	local names, missing = {}, {}
	for fn in outside.read(path .. ".h"):gmatch("([%w_]+)%([^\n]*;\n") do
		if library.header.functions[fn] then
			names[#names + 1] = fn
		end
	end
	-- What has to be in each field, if it can be read.
	local wanted = {}
	for field, what in outside.read(path .. ".fields"):gmatch("field (%S+) (%S+)\n") do
		names[#names + 1], wanted[field] = field, what
	end
	local derived = library:derive(names, name .. " 1")
	for _, one in ipairs(derived.missing) do
		missing[one.name] = true
		if is_shown then
			outside.print("missing", one.name, one.question)
		end
	end
	local good = {}
	for _, one in ipairs(names) do
		if not missing[one] then
			good[#good + 1] = one
		end
	end
	derived = library:derive(good, name .. " 1").library
	local functions, more = load(name, good)
	if not functions then
		error(more[1].message, 0)
	end
	new[name] = more
	for _, one in ipairs(good) do
		local takes = {}
		for _, plan in ipairs(derived.calls[one].params) do
			takes[name .. " " .. plan.kind] = true
		end
		callables[#callables + 1] = { name = one, call = functions[(one:gsub("%.", "_"))], wanted = wanted[one], plan = derived.calls[one], from = name, takes = takes }
		for _, ending in ipairs({ "_set", "_append", "_reset", "_replace", "_stir" }) do
			if one:sub(-#ending) == ending then
				moving[#moving + 1] = callables[#callables]
			end
		end
		if one:find("_on$") or one:find("_run$") or one:find("_%w+_work$") then
			calling[#calling + 1] = callables[#callables]
		end
	end
	for layout_name, make in pairs(more) do
		local layout = derived.layouts[layout_name]
		layouts[#layouts + 1] = { name = layout_name, from = name, new = make, fields = layout and layout.fields or {} }
	end
	whys.all = (whys.all or 0) + #names
	whys.good = (whys.good or 0) + #good
	outside.take_descriptor()
end
-- So that a seed gives the same each time.
table.sort(layouts, function(a, b) return a.name .. " " .. a.from < b.name .. " " .. b.from end)

-- How many of each type a program has: with few, they have more to do with each other.
local MOST = 2 + random(9)
local function put(pool, name, value)
	pool[name] = pool[name] or {}
	pool[name][random(MOST) + 1] = value
end
local function any(pool, name)
	local list = pool[name] or {}
	local at = random(MOST)
	for index = 0, MOST - 1 do
		local value = list[(at + index) % MOST + 1]
		if value ~= nil then
			return value
		end
	end
	return nil
end

-- A mistake of ours, and not a refusal.
local BROKEN = { "attempt to", "bad argument", "cannot convert", "not enough memory", "stack overflow", "C says", "expected near" }
local step = ""
local function try(what, f, ...)
	step = what
	if is_shown then
		outside.print(what)
		outside.flush()
	end
	local results = { pcall(f, ...) }
	if results[1] then
		succeeded = succeeded + 1
		called[what] = (called[what] or 0) + 1
	else
		refused = refused + 1
		local why = tostring(results[2])
		for _, text in ipairs(BROKEN) do
			if why:find(text, 1, true) then
				error(what .. ": " .. why, 0)
			end
		end
		why = why:gsub("^[^ ]*:%d+: ", ""):gsub("^[%w_., ]*: ", ""):gsub("%d+", "0")
		whys[why] = (whys[why] or 0) + 1
		-- Mostly, a program doesn't go on with what is closed.
		for _, pool in pairs(chance(80) and handles or {}) do
			for at = 1, MOST do
				if pool[at] and not pool[at]:is_open() then
					pool[at] = nil
				end
			end
		end
	end
	return results
end

local ODD = { -1, 0, 0.5, 1, 7, 8, 15, 16, 1000, 1e9, 2 ^ 31, 2 ^ 32 - 1, 2 ^ 53, 1 / 0, 0 / 0 }
local function a_number(plan)
	if plan.values[1] and chance(70) then
		return plan.values[random(#plan.values) + 1]
	elseif chance(30) then
		return ODD[random(#ODD) + 1]
	end
	return math.max(plan.lo, 0) + random(math.min(plan.hi - math.max(plan.lo, 0) + 1, 9))
end

local function a_memory(name)
	local list = {}
	for _, layout in ipairs(layouts) do
		if layout.name == name then
			list[#list + 1] = layout
		end
	end
	if #list > 0 and (chance(50) or not any(memories, name)) then
		local results = try("new " .. name, list[random(#list) + 1].new, chance(50) and 1 or random(12))
		if results[1] then
			put(memories, name, results[2])
		end
	end
	return any(memories, name)
end

local act
local depth = 0
-- What a callback was shown last, as that is there for a short time only: { key, value }. key: as in `handles`
local shown
-- Which objects were given to one call, as they may be connected since: from each handle to such pairs of others. Keeps
-- none of them. near: those that have to do with the callback that runs, or nil
local together, near = setmetatable({}, { __mode = "k" }), nil
local LOOSE = { __mode = "v" }

-- The objects among some arguments, and what was given to a call with them before.
local function near_to(one, arguments)
	local found, is_there = {}, {}
	local function add(pair)
		if pair.value and not is_there[pair.value] and #found < 12 then
			is_there[pair.value] = true
			found[#found + 1] = pair
		end
	end
	for _, is_before in ipairs({ false, true }) do
		for _, plan in ipairs(one.plan.params) do
			local value = plan.how == "handle" and arguments[plan.index]
			if value and not is_before then
				add(setmetatable({ key = one.from .. " " .. plan.kind, value = value }, LOOSE))
			end
			for _, other in ipairs(value and is_before and together[value] or {}) do
				add(other)
			end
		end
	end
	return found
end

-- An object, now and then of the other library, whose types have the same names.
local function a_handle(kind, from)
	if shown and shown.key == from .. " " .. kind and chance(60) then
		return shown.value
	end
	local fitting = {}
	for _, one in ipairs(near and chance(75) and near or {}) do
		if one.key == from .. " " .. kind and one.value then
			fitting[#fitting + 1] = one.value
		end
	end
	if #fitting > 0 then
		return fitting[random(#fitting) + 1]
	end
	return any(handles, (chance(95) and from or from == "one" and "two" or "one") .. " " .. kind)
end
local TEXTS = { "", "a", "hello", ("x"):rep(500) }

-- all: the arguments of the call that this one is for, as far as they are there. Keeps none of them, as a callback that kept
-- its keeper would never be freed
local function an_argument(plan, from, one, all)
	local how = plan.how
	if plan.nullable and chance(20) then
		return nil
	elseif how == "handle" then
		return a_handle(plan.kind, from)
	elseif how == "memory" then
		return a_memory(plan.memory)
	elseif how == "string" then
		return TEXTS[random(#TEXTS) + 1] .. random(100)
	elseif how == "boolean" then
		return chance(50)
	elseif how == "callback" then
		local callback = plan.callback
		return function(...)
			local before = near
			depth, near = depth + 1, near_to(one, all)
			for index, param in ipairs(callback.params) do
				local value = select(index, ...)
				if param.how == "handle" and value then
					shown = { key = from .. " " .. param.kind, value = value }
					if chance(70) then
						put(handles, shown.key, value)
					end
				end
			end
			for _ = 1, depth < 4 and random(7) or 0 do
				act()
			end
			if chance(20) then
				collectgarbage()
			end
			depth, shown, near = depth - 1, nil, before
			if chance(10) then
				error("on purpose", 0)
			end
			return callback.result and a_number(callback.result)
		end
	end
	return a_number(plan)
end

local function call(one)
	local arguments, count = {}, 0
	local given_ones = setmetatable({}, LOOSE)
	for _, plan in ipairs(one.plan.params) do
		if plan.index > 0 then
			local value = an_argument(plan, one.from, one, given_ones)
			-- No value of that type is there yet.
			if value == nil and not plan.nullable then
				return
			end
			arguments[plan.index], count = value, math.max(count, plan.index)
			given_ones[plan.index] = value
		end
	end
	-- Enough for LuaJIT to compile it.
	for _ = 1, depth == 0 and chance(3) and 150 or 1 do
		local results = try(one.name, one.call, unpack(arguments, 1, count))
		if results[1] then
			local group = near_to({ plan = one.plan, from = one.from }, arguments)
			if one.wanted == "bytes" and results[2] ~= nil then
				local memory = results[2]
				local size = memory:size()
				if size > 0 and memory:text(0, size) ~= ("m"):rep(size - 1) .. "z" then
					error(one.name .. ": the wrong bytes are there, " .. size .. " of them", 0)
				end
			elseif one.wanted and one.wanted ~= "any" and results[2] ~= nil and tostring(results[2]) ~= one.wanted then
				error(one.name .. ": the wrong thing is there: " .. tostring(results[2]):sub(1, 40), 0)
			end
			for index = 1, count do
				local value = arguments[index]
				if type(value) == "table" and #group > 1 then
					together[value] = group
				end
			end
			local at = 1
			for _, result in ipairs(one.plan.results) do
				for _ = 1, result.count do
					at = at + 1
					if result.how == "handle" and results[at] then
						local key = one.from .. " " .. result.kind
						put(handles, key, results[at])
						-- It may be connected to what the call was given.
						if #group < 12 then
							group[#group + 1] = setmetatable({ key = key, value = results[at] }, LOOSE)
						end
						together[results[at]] = group
						for _, pair in ipairs(group) do
							if pair.value then
								together[pair.value] = group
							end
						end
					elseif (result.how == "window" or result.how == "copy") and results[at] then
						put(memories, result.memory, results[at])
					end
				end
			end
		end
	end
end

function act()
	local what = #callables > 0 and random(20) or 19
	if what < 14 then
		local one = callables[random(#callables) + 1]
		if #calling > 0 and chance(15) then
			one = calling[random(#calling) + 1]
		end
		if near and #moving > 0 and chance(30) then
			one = moving[random(#moving) + 1]
		end
		-- In a callback, mostly something with what is at hand.
		local wanted = shown or near and near[1] and near[random(#near) + 1]
		for _ = 1, wanted and 20 or 0 do
			if not one.takes[wanted.key] then
				local list = near and #moving > 0 and chance(50) and moving or callables
				one = list[random(#list) + 1]
			end
		end
		call(one)
	elseif what == 14 then
		-- Lets go of something.
		local pool = chance(50) and handles or memories
		local names = {}
		for name in pairs(pool) do
			names[#names + 1] = name
		end
		table.sort(names)
		if #names > 0 then
			pool[names[random(#names) + 1]][random(MOST) + 1] = nil
		end
	elseif what == 15 and chance(30) then
		collectgarbage()
	elseif what == 16 then
		local bytes = a_memory("Bytes")
		if bytes then
			try("write_string", bytes.write_string, bytes, random(12), "abc")
		end
	elseif what == 17 then
		local bytes = any(memories, "Bytes")
		if bytes then
			local from = random(20)
			local results = try("subarray", bytes.subarray, bytes, from, random(20))
			if results[1] then
				put(memories, "Bytes", results[2])
			end
		end
	elseif what == 18 and depth == 0 and chance(10) then
		-- Another part of the program begins, and wants more of a library.
		local name = chance(50) and "one" or "two"
		local fresh = {}
		for key, value in pairs(entries[name]) do
			fresh[key] = value
		end
		local results = try("load", function()
			local functions, more = load(name, { name .. "_late" })
			if not functions then
				error(more[1].message, 0)
			end
			return functions
		end)
		entries[name] = fresh
		local late = results[1] and results[2][name .. "_late"]
		local bytes = late and a_memory("Bytes")
		if bytes then
			try("late", late, bytes, 5)
			try("late", late, bytes)
		end
	else
		local layout = layouts[random(#layouts) + 1]
		local memory = #layout.fields > 0 and a_memory(layout.name)
		if memory then
			local field = layout.fields[random(#layout.fields) + 1]
			if field.can_set then
				local value
				if field.how == "memory" then
					value = a_memory(field.memory)
				elseif field.how ~= "numbers" and field.how ~= "bytes" and field.how ~= "text" then
					value = a_number(field)
				end
				local set = memory["set_" .. field.name]
				if value and set then
					try("set_" .. field.name, set, memory, random(3), value)
				end
			end
		end
	end
end

-- Whatever ends the process, this says where it was.
local function run()
	for _ = 1, 1500 do
		act()
	end
end
local ok, why = pcall(run)
if not ok then
	error("seed " .. seed .. ", after " .. step .. ": " .. tostring(why), 0)
end
handles, memories = {}, {}
-- Compiled code holds what it was compiled with.
outside.forget_compiled()
for _ = 1, 6 do
	collectgarbage()
	bind.count()
end
-- LuaJIT itself can hold some more: with the last code that it tried to compile, and on stacks.
if bind.count() < 0 or bind.count() > 3 then
	error("seed " .. seed .. ": " .. bind.count() .. " objects are left", 0)
end
local kinds = 0
for _ in pairs(called) do
	kinds = kinds + 1
end
outside.print(("%d of %d functions callable, %d of them called, %d calls, %d refused"):format(whys.good, whys.all, kinds, succeeded, refused))
if outside.arguments[4] == "why" then
	for text, count in pairs(whys) do
		outside.print(count, text)
	end
end
