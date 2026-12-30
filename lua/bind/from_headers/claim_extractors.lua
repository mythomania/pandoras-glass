-- Readers of sources that programs can read, for the C library and HarfBuzz: each turns one notation into claims. They
-- run here while claims are developed, and what they write ships in data/c/claims. docs/c.md, "Writing claims", has the rules.
--
-- reader(read, list, header, add): read(path) -> a file of the source; list(directory, ending) -> the names in it;
--   header: of the library, from lua/bind; add(function, parameters, place, claims): claims as text
-- comments: bind/comments.lua. checks: c_assertions.lua
-- A source is only believed about a function if its parameters fit the header's: as many, and pointers in the same places.
local comments, checks = ...

local readers = {}

local function split(text)
	local parts, depth, current = {}, 0, ""
	for one in text:gmatch(".") do
		if one == "(" or one == "[" then
			depth = depth + 1
		elseif one == ")" or one == "]" then
			depth = depth - 1
		end
		if one == "," and depth == 0 then
			parts[#parts + 1], current = current, ""
		else
			current = current .. one
		end
	end
	if current:match("%S") and not current:match("^%s*void%s*$") then
		parts[#parts + 1] = current
	end
	return parts
end

-- The name of a parameter as C writes it.
local function name_of(param)
	param = param:gsub("%s*[%u_]*UNUSED%s*$", ""):gsub("%b[]", ""):gsub("%s+$", "")
	return param:match("%(%s*%*%s*([%w_]+)%s*%)") or param:match("([%w_]+)$") or ""
end

local function line_of(text, at)
	return select(2, text:sub(1, at):gsub("\n", "")) + 1
end

local function is_pointer(param)
	local kind = param.type
	while kind.kind == "name" do
		kind = kind.to
	end
	return kind.kind == "pointer" or kind.kind == "array"
end

-- Whether a type is `char **`.
local function is_list_of_texts(kind)
	for depth = 0, 2 do
		while kind and kind.kind == "name" do
			kind = kind.to
		end
		if depth == 2 then
			return kind ~= nil and kind.kind == "integer" and kind.size == 1
		end
		kind = kind and kind.to
	end
end

-- Whether what a source says is about this function: `pointers`: for each parameter, whether it is one.
local function fits(fn, pointers)
	local params = fn.type.params or {}
	if #params ~= #pointers and not (fn.type.variadic and #pointers >= #params) then
		return false
	end
	for index, param in ipairs(params) do
		if is_pointer(param) ~= pointers[index] then
			return false
		end
	end
	return true
end

-- man-pages ----------------------------------------------------------------------------------------------------------

-- A page's text without the commands of troff. Words that belong together keep together.
local function plain(text)
	text = ("\n" .. text):gsub("\n%.\\\"[^\n]*", ""):gsub("\\f%b[]", ""):gsub("\\f[%aP]", ""):gsub("\\~", "\1")
		:gsub("\\&", ""):gsub("\\%-", "-"):gsub("\\c", "")
	text = text:gsub("\n%.(%u%u?) ([^\n]*)", function(command, rest)
		if #command == 2 and command:match("^[BIR][BIR]$") then
			rest = rest:gsub('"([^"]*)"', function(quoted)
				return (quoted:gsub(" ", "\1"))
			end):gsub("\\ ", "\1"):gsub(" ", ""):gsub("\1", " ")
			return "\n" .. rest
		elseif command == "B" or command == "I" then
			return "\n" .. rest:gsub('"', "")
		end
		return "\n." .. command .. " " .. rest
	end)
	return (text:gsub("\1", " "))
end

-- Whole sentences and what they mean. One that isn't here says nothing.
local ERRNO = "errno is set to indicate the error"
local SENTENCES = {
	["On error, -1 is returned, and " .. ERRNO] = { "is_failure(-1)", "sets_errno()" },
	["On error, -1 is returned and " .. ERRNO] = { "is_failure(-1)", "sets_errno()" },
	["On error, -1 is returned, " .. ERRNO .. ", and pipefd is left unchanged"] = { "is_failure(-1)", "sets_errno()" },
	["On error, the value (off_t)\\ -1 is returned and " .. ERRNO] = { "is_failure(-1)", "sets_errno()" },
	["On failure, -1 is returned and " .. ERRNO] = { "is_failure(-1)", "sets_errno()" },
	["On failure, -1 is returned, and " .. ERRNO] = { "is_failure(-1)", "sets_errno()" },
	["On failure, it returns -1, and " .. ERRNO] = { "is_failure(-1)", "sets_errno()" },
	["On failure both calls return -1, with errno set to indicate the error"] = { "is_failure(-1)", "sets_errno()" },
	["These calls return the number of bytes received, or -1 if an error occurred"] = { "is_failure(-1)" },
	["In the event of an error, " .. ERRNO] = { "sets_errno()" },
	["On error, these functions set errno to indicate the error"] = { "sets_errno()" },
	["On error, NULL is returned, and " .. ERRNO] = { "is_failure(NULL)", "sets_errno()" },
	["If an error occurs, NULL is returned and " .. ERRNO] = { "is_failure(NULL)", "sets_errno()" },
	["On failure, these functions return NULL, and " .. ERRNO] = { "is_failure(NULL)", "sets_errno()" },
	["On error, the value MAP_FAILED (that is, (void\\ *)\\ -1) is returned, and " .. ERRNO] =
		{ "is_failure(MAP_FAILED)", "sets_errno()" },
	["On success, zero is returned"] = { "is_zero_on_success(result)" },
	["If the connection or binding succeeds, zero is returned"] = { "is_zero_on_success(result)" },
}
-- The same for sentences that begin with the functions they are about.
local NAMED = {
	["return 0 for success"] = { "is_zero_on_success(result)" }, ["return zero on success"] = { "is_zero_on_success(result)" },
	["returns zero on success"] = { "is_zero_on_success(result)" }, ["returns 0 on success"] = { "is_zero_on_success(result)" },
	["function returns 0 on success"] = { "is_zero_on_success(result)" },
	["return 0 on success and -1 on error"] = { "is_zero_on_success(result)", "is_failure(-1)" },
	["returns 1 if signum is a member of set, 0 if signum is not a member, and -1 on error"] = { "is_failure(-1)" },
}

-- The functions of a page that a text names, as a set, or nil if it names none.
local function named_in(text, page)
	local names
	for name in text:gmatch("([%w_]+)%(%)") do
		if page[name] then
			names = names or {}
			names[name] = true
		end
	end
	return names
end

-- What the section RETURN VALUE says: { [function] = claims }. A sentence that names functions is about these; one that
-- doesn't, about those that its paragraph names; and if that names none, about those of the page about which nothing else is
-- said, neither in a sentence that is known nor in one that isn't.
local function returned(section, page)
	local claims, unnamed, unread = {}, {}, {}
	for name in pairs(page) do
		claims[name] = {}
	end
	-- Commands that aren't text separate paragraphs.
	section = (section .. "\n"):gsub("\n%.%a+[^\n]*", "\n\n"):gsub("%s*\n%s*\n%s*", "\2"):gsub("\n", " "):gsub("  +", " ")
	for paragraph in section:gmatch("[^\2]+") do
		local own = named_in(paragraph, page)
		-- What stands in brackets after "On success" and "On error" only explains.
		local text = paragraph:gsub("%.%)", ")."):gsub("(On %a+) %b(),", "%1,"):gsub("(indicate the error) %b()", "%1") .. " "
		for sentence in text:gmatch("(.-)%. +") do
			sentence = sentence:gsub("^%s+", "")
			local whole = SENTENCES[sentence]
			local about = named_in(sentence, page) or own
			if whole and sentence:find("^O?n? ?%a+ these functions") or sentence:find("these functions", 1, true) then
				about = page
			end
			if not whole then
				local rest = sentence:gsub("^The ", ""):gsub("^both ", "")
				local list = rest:match("^([%w_]+%(%).*%(%)) ") or rest:match("^([%w_]+%(%)) ")
				whole = list and NAMED[rest:sub(#list + 2)]
			end
			for name in pairs(whole and about or {}) do
				for _, claim in ipairs(whole) do
					claims[name][#claims[name] + 1] = claim
				end
			end
			if whole and not about then
				for _, claim in ipairs(whole) do
					unnamed[#unnamed + 1] = claim
				end
			elseif not whole and sentence:find("return") and (sentence:find("^On [ef]") or sentence:find("on error", 1, true)
				or sentence:find("on failure", 1, true) or sentence:find("an error", 1, true) and not sentence:find("^On success")) then
				for name in pairs(named_in(sentence, page) or {}) do
					unread[name] = true
				end
			end
		end
	end
	for name, own in pairs(claims) do
		if #own == 0 and not unread[name] then
			claims[name] = unnamed
		end
	end
	return claims
end

readers["man-pages"] = function(read, list, header, add)
	for _, section in ipairs({ "2", "3" }) do
		for _, file in ipairs(list("man/man" .. section, "." .. section)) do
			local place = "man" .. section .. "/" .. file
			local text = read("man/" .. place)
			if not text:find("^%.so ") then
				text = plain(text)
				local synopsis = (text:match("\n%.SH SYNOPSIS\n(.-)\n%.SH ") or "") .. "\n.YS"
				local page, found = {}, {}
				for prototype in synopsis:gmatch("\n%.SY ([^\n]*%(.-)\n%.YS") do
					prototype = prototype:gsub("\n%.%a+[^\n]*", ""):gsub("\n", " "):gsub("/%*.-%*/", " ")
					local head, inside = prototype:match("^(.-)%((.*)%)%s*;?%s*$")
					local name = head and head:match("([%w_]+)%s*$")
					local fn = name and header.functions[name]
					if name then
						page[name] = true
					end
					if fn and head:match("^[%w_ %*]*[ %*]" .. name) then
						-- Parameters that are used in lengths before they are declared.
						local params, names, pointers = split((inside:gsub("^[^;]*;%s*", ""))), {}, {}
						if params[#params] and params[#params]:match("^%s*%.%.%.") then
							params[#params] = nil
						end
						local is_case = false
						for index, param in ipairs(params) do
							names[index] = name_of(param)
							pointers[index] = param:find("[%*%[]") ~= nil
							is_case = is_case or param:find("^%s*[%u_]+%s*$") ~= nil
						end
						local number = name == "syscall" and params[1] and params[1]:match("^%s*(SYS_[%w_]+)%s*$")
						if number then
							-- A call that has no function of its own: a case of syscall.
							names[1] = "number"
							found["syscall." .. number] = { params = params, names = names, number = number }
						elseif fits(fn, pointers) and not is_case then
							found[name] = { params = params, names = names }
						end
					end
				end
				local results = returned(text:match("\n%.SH RETURN VALUE\n(.-)\n%.SH ") or "", page)
				local always = text:match("\n%.SH ERRORS\nThese functions are always successful") ~= nil
				for name, own in pairs(found) do
					local claims, known = {}, {}
					for _, one in ipairs(own.names) do
						known[one] = true
					end
					if own.number then
						claims[1] = "is_case(number, " .. own.number .. ")"
					end
					for index, param in ipairs(own.params) do
						local type = own.number and index > 1 and param:match("^%s*(.-)[%w_]+%s*$")
						if type and type ~= "" then
							claims[#claims + 1] = "has_type(" .. own.names[index] .. ", \"" .. type:gsub("_Nullable", ""):gsub("%s+$", "") .. "\")"
						end
						local length = param:match("%[([^%]]*)%]")
						length = length and length:gsub("restrict", ""):gsub("%s", "")
						if length and known[length] then
							claims[#claims + 1] = "is_length_of(" .. length .. ", " .. own.names[index] .. ")"
						elseif length and tonumber(length) then
							claims[#claims + 1] = "has_length(" .. own.names[index] .. ", " .. length .. ")"
						end
						if param:find("_Nullable", 1, true) then
							claims[#claims + 1] = "may_be_null(" .. own.names[index] .. ")"
						end
					end
					for _, claim in ipairs(results[own.number and "syscall" or name] or {}) do
						claims[#claims + 1] = claim
					end
					if always then
						claims[#claims + 1] = "never_fails()"
					end
					add(name, own.names, place, claims)
				end
			end
		end
	end
	-- One page for each case of fcntl.
	for _, file in ipairs(list("man/man2const", ".2const")) do
		local place = "man2const/" .. file
		local synopsis = plain(read("man/" .. place)):match("\n%.SH SYNOPSIS\n(.-)\n%.SH ") or ""
		for inside in (synopsis .. "\n.YS"):gmatch("\n%.SY int fcntl%((.-)%)%s*;%s*\n%.YS") do
			local params = split((inside:gsub("\n", " ")))
			local case = params[2] and params[2]:match("^%s*(F_[%w_]+)%s*$")
			if case and #params <= 3 then
				local claims, names = { "is_case(op, " .. case .. ")" }, { "fd", "op" }
				local kind, name = (params[3] or ""):match("^%s*([%w_ ]-)%s+([%w_]+)%s*$")
				if name then
					names[3] = name
					claims[2] = "has_type(" .. name .. ", \"" .. kind .. "\")"
				end
				if #params == 2 or name then
					add("fcntl." .. case, names, place, claims)
				end
			end
		end
	end
end

-- syzkaller ----------------------------------------------------------------------------------------------------------

-- The names that system calls have in the C library, and structs in its headers, where they differ.
local CALLS = { rt_sigprocmask = "sigprocmask", rt_sigpending = "sigpending", rt_sigtimedwait = "sigtimedwait" }
local STRUCTS = { send_msghdr = "msghdr", recv_msghdr = "msghdr" }
local DIRECTIONS = { ["in"] = "only_reads", out = "only_writes", inout = "reads_and_writes" }

-- syzkaller describes the kernel's calls, and what it may be given, to find what breaks. So its flags and ranges don't
-- say what is safe, and aren't read.
readers.syzkaller = function(read, list, header, add)
	-- Which resources are descriptors.
	local descriptors, lines = { fd = true }, {}
	for _, file in ipairs(list("sys/linux", ".txt")) do
		local number = 0
		if not file:match("^auto") then
			for line in read("sys/linux/" .. file):gmatch("([^\n]*)\n") do
				number = number + 1
				lines[#lines + 1] = { text = line, place = "sys/linux/" .. file .. ":" .. number }
			end
		end
	end
	local is_growing = true
	while is_growing do
		is_growing = false
		for _, line in ipairs(lines) do
			local name, of = line.text:match("^resource ([%w_]+)%[([%w_]+)%]")
			if name and descriptors[of] and not descriptors[name] then
				descriptors[name], is_growing = true, true
			end
		end
	end
	-- params: of the function in the header, or nil for fields
	local function describe(names, kinds, prefix, params)
		local claims = {}
		local known = {}
		for index, name in ipairs(names) do
			known[name] = index
		end
		for index, kind in ipairs(kinds) do
			local name = prefix .. names[index]
			local word, first, rest = kind:match("^(%a+)%[([%w_]+)(.*)%]")
			if descriptors[kind:match("^[%w_]+")] then
				claims[#claims + 1] = "is_handle(" .. name .. ", Descriptor)"
			elseif word == "ptr" and DIRECTIONS[first] then
				claims[#claims + 1] = DIRECTIONS[first] .. "(" .. name .. ")"
				local of = rest:match("^, ([%w_]+)") or ""
				if of == "string" or of == "filename" then
					claims[#claims + 1] = "is_string(" .. name .. ")"
				elseif of ~= "array" and of ~= "buffer" and prefix == "" then
					local has_length = false
					for _, other in ipairs(kinds) do
						has_length = has_length or other:match("^%a+%[" .. names[index] .. "[%],]") ~= nil
					end
					-- A struct of the kernel's isn't one if C has a pointer to numbers.
					local pointer = params[index] and params[index].type or { kind = "", to = { kind = "" } }
					while pointer.kind == "name" do
						pointer = pointer.to
					end
					local target = pointer.to
					while target.kind == "name" do
						target = target.to
					end
					if not has_length and (target.kind == "record") == (of:find("^u?int") == nil) then
						claims[#claims + 1] = "is_one(" .. name .. ")"
					end
				end
				if rest:match(", opt$") then
					claims[#claims + 1] = "may_be_null(" .. name .. ")"
				end
			elseif word == "buffer" and DIRECTIONS[first] then
				claims[#claims + 1] = DIRECTIONS[first] .. "(" .. name .. ")"
				claims[#claims + 1] = "is_plain(" .. name .. ")"
			elseif (word == "len" or word == "bytesize") and known[first] then
				-- The length of a struct is in bytes.
				local of = kinds[known[first]]
				local is_bytes = word == "bytesize" or of:match("^ptr%[%a+, [%w_]+") and not of:find("array[", 1, true)
				claims[#claims + 1] = (is_bytes and "is_size_of(" or "is_length_of(") .. name .. ", " .. prefix .. first .. ")"
			end
		end
		return claims
	end
	local at = 0
	while at < #lines do
		at = at + 1
		local line = lines[at]
		local name, inside, result = line.text:match("^([%w_]+)(%b())%s*(.*)$")
		name = CALLS[name] or name
		local fn = name and header.functions[name]
		if fn then
			local names, kinds, pointers = {}, {}, {}
			for index, param in ipairs(split(inside:sub(2, -2))) do
				names[index], kinds[index] = param:match("^%s*([%w_]+) (.*)$")
				-- "vma": an address
				pointers[index] = kinds[index]:find("^ptr") ~= nil or kinds[index]:find("^buffer") ~= nil
					or kinds[index]:find("^vma") ~= nil
			end
			-- The kernel's calls for signals take the size of the set, too.
			if CALLS[line.text:match("^[%w_]+")] and #names == #(fn.type.params or {}) + 1 then
				names[#names], kinds[#kinds], pointers[#pointers] = nil, nil, nil
			end
			if fits(fn, pointers) then
				local claims = describe(names, kinds, "", fn.type.params)
				if descriptors[result:match("^[%w_]+")] then
					claims[#claims + 1] = "is_handle(result, Descriptor)"
				end
				add(name, names, line.place, claims)
			end
		end
		-- A struct.
		local struct = line.text:match("^([%w_]+) {$")
		struct = STRUCTS[struct] or struct
		if struct and header.records["struct " .. struct] then
			local names, kinds, start = {}, {}, at
			while lines[at + 1] and lines[at + 1].text ~= "}" do
				at = at + 1
				local field, kind = lines[at].text:match("^\t([%w_]+)\t+(.-)%s*$")
				if field then
					names[#names + 1], kinds[#kinds + 1] = field, kind:gsub("%s*%(%w+.*%)$", "")
				end
			end
			local fields = {}
			for _, field in ipairs(header.records["struct " .. struct].fields) do
				fields[field.name or ""] = true
			end
			local all = true
			for _, one in ipairs(names) do
				all = all and fields[one] ~= nil
			end
			if all then
				add("", {}, lines[start].place, describe(names, kinds, struct .. "."))
			end
		end
	end
end

-- LLVM ---------------------------------------------------------------------------------------------------------------

-- LLVM's table of what functions of C libraries don't do, on which its optimizer relies: inferNonMandatoryLibFuncAttrs.
readers.llvm = function(read, _, header, add)
	local text = read("BuildLibCalls.cpp")
	local start = text:find("inferNonMandatoryLibFuncAttrs%(Function")
	local names, is_body, at = {}, false, start
	for line in text:sub(start):gmatch("([^\n]*)\n") do
		local case = line:match("^%s*case LibFunc_([%w_]+):")
		if case then
			if is_body then
				names, is_body = {}, false
			end
			names[#names + 1] = case
		else
			is_body = true
			local what, index = line:match("set(%w+)%(F, (%d+)%)")
			local word = what == "DoesNotCapture" and "is_not_captured" or what == "OnlyReadsMemory" and "only_reads"
			for _, name in ipairs(word and names or {}) do
				local fn = header.functions[name]
				local params = fn and fn.type.params or {}
				local param = params[index + 1]
				if param and is_pointer(param) then
					local own = {}
					for position, one in ipairs(params) do
						own[position] = one.name or "_" .. position
					end
					add(name, own, "llvm/lib/Transforms/Utils/BuildLibCalls.cpp:" .. line_of(text, at),
						{ word .. "(" .. own[index + 1] .. ")" })
				end
			end
			if line:find("break;", 1, true) then
				names = {}
			end
		end
		at = at + #line + 1
	end
end

-- Vala ---------------------------------------------------------------------------------------------------------------

-- Vala's bindings say which function ends an object, and which functions make one: those whose result isn't `unowned`.
readers.vala = function(read, _, header, add)
	local text = read("vapi/posix.vapi")
	for at, attributes, class, body in text:gmatch("()%[CCode %(([^\n]*)%)%]\n%s*%[?C?o?m?p?a?c?t?%]?%s*public class ([%w_]+) (%b{})") do
		local object, ends = attributes:match('cname = "([%w_]+)"'), attributes:match('free_function = "([%w_]+)"')
		local fn = ends and header.functions[ends]
		local first = fn and (fn.type.params or {})[1]
		if first and #fn.type.params == 1 then
			local place = "vapi/posix.vapi:" .. line_of(text, at)
			add(ends, { "it" }, place, { "releases(it)" })
			for name, made in pairs(header.functions) do
				local to = made.type.to
				local is_made = body:find('"' .. name .. '"', 1, true) or text:find("\tpublic " .. class .. "%?? " .. name .. " %(")
				if to and to.kind == "pointer" and to.to and to.to.name == object and is_made then
					local names = {}
					for index, param in ipairs(made.type.params or {}) do
						names[index] = param.name or "_" .. index
					end
					add(name, names, place, { "is_released_by(result, " .. ends .. ")" })
				end
			end
		end
	end
end

-- Comments -----------------------------------------------------------------------------------------------------------

-- The comments of a library's source code, in the notation that comments.lua reads.
readers.comments = function(read, list, header, add)
	-- The types that HarfBuzz registers with the functions that end them.
	local ends = {}
	for at, name in read("hb-gobject-structs.cc"):gmatch("()\nHB_DEFINE_OBJECT_TYPE %((%w[%w_]*)%)") do
		local destroy = "hb_" .. name .. "_destroy"
		if header.functions[destroy] then
			ends["hb_" .. name .. "_t"] = destroy
			add(destroy, { "object" }, "src/hb-gobject-structs.cc:" .. line_of(read("hb-gobject-structs.cc"), at + 1),
				{ "releases(object)" })
		end
	end
	for _, ending in ipairs({ ".cc", ".h" }) do
		for _, file in ipairs(list("", ending)) do
			local text = read(file)
			for at, comment, after in text:gmatch("()/%*%*\n(.-)%*%*?/()") do
				local name = comments.name(comment)
				local fn = name and header.functions[name]
				local inside = fn and text:sub(after, after + 4000):match("^[^;{]-%f[%w_]" .. name .. "%s*(%b())")
				if inside then
					local names, pointers = {}, {}
					for index, param in ipairs(split((inside:sub(2, -2):gsub("/%*.-%*/", ""):gsub("%s+", " ")))) do
						names[index] = name_of(param)
						pointers[index] = fn.type.params[index] and is_pointer(fn.type.params[index]) or false
					end
					if #names == #(fn.type.params or {}) then
						local claims, lists = {}, { result = is_list_of_texts(fn.type.to) }
						for index, own in ipairs(names) do
							lists[own] = is_list_of_texts(fn.type.params[index].type)
						end
						local to = fn.type.to
						local object = to and to.kind == "pointer" and to.to.name
						for _, claim in ipairs(comments.read("\n" .. comment, names, lists)) do
							claim = claim:gsub("%?", ends[object] or "?")
							if not claim:find("?", 1, true) then
								claims[#claims + 1] = claim
							end
						end
						add(name, names, "src/" .. file .. ":" .. line_of(text, at), claims)
					end
				end
			end
		end
	end
end

-- Checks ------------------------------------------------------------------------------------------------------------

-- Box2D and Box3D, which are written alike: "b2" and "B2_" in one are "b3" and "B3_" in the other.
readers.checks = function(read, list, header, add, note, digit)
	local files = {}
	for _, one in ipairs({ { "src/", ".c" }, { "src/", ".h" }, { "include/box" .. digit .. "d/", ".h" } }) do
		for _, name in ipairs(list(one[1], one[2])) do
			files[#files + 1] = { path = one[1] .. name, text = (read(one[1] .. name):gsub("\r", "")) }
		end
	end
	local function resolve(type)
		while type.kind == "name" do
			type = type.to
		end
		return type
	end
	local b, B = "b" .. digit, "B" .. digit .. "_"
	local function own_names(texts, before)
		local set = {}
		for name in texts:gmatch("%S+") do
			set[before .. name] = true
		end
		return set
	end
	local ids, shapes = own_names("WorldId BodyId ShapeId ChainId JointId ContactId", b), {}
	for _, name in ipairs(resolve(header.typedefs[b .. "ShapeType"]).record.constants) do
		shapes[#shapes + 1] = name ~= b .. "_shapeTypeCount" and name or nil
	end
	checks(files, header, {
		macros = own_names("ASSERT CHECK_INPUT CHECK_INPUT_RETURN", B), resolve = resolve,
		-- What they get is written into the recording. src/recording.h
		copying = own_names("REC REC_CREATE REC_QUERY UNUSED CHECK_DEF CHECK_JOINT_DEF", B),
		finite = own_names("IsValidFloat IsValidVec2 IsValidVec3 IsValidPos IsValidPosition", b),
		kinds = { { call = b .. "GetJointSimCheckType", question = b .. "Joint_GetType" } },
		fields = { { field = "shape.type", from = b .. "ShapeId", question = b .. "Shape_GetType", all = shapes },
			{ field = "joint.type", from = b .. "JointId", question = b .. "Joint_GetType", all = {} },
			{ field = "base.type", from = b .. "JointId", question = b .. "Joint_GetType", all = {} } },
		-- What the ids check before each call, and that nothing is called while a world is locked.
		impossible = { "world == NULL", "world->locked", "world->locked == true" },
		ids = ids, type_of = function(fn, path)
			local type, is_in_id, owner = nil, false, nil
			local first, rest = path:match("^([^.]+)%.?(.*)$")
			for index, param in ipairs(fn.params) do
				if param.name == first then
					type = header.functions[fn.name].type.params[index].type
				end
			end
			if not type then
				return nil, false
			end
			for part in rest:gmatch("[^.]+") do
				is_in_id = is_in_id or ids[type.name] == true
				local whole = resolve(type).kind == "pointer" and resolve(type).to or type
				owner, type = whole.name, resolve(whole)
				local found = nil
				for _, field in ipairs(type.kind == "record" and type.record.fields or {}) do
					found = field.name == part and field.type or found
				end
				if not found then
					return nil, false
				end
				type = found
			end
			local own = resolve(type)
			local target = own.kind == "pointer" and own.to or type
			return setmetatable({ label = target.name }, { __index = own }), is_in_id, owner
		end }, add, note)
end

return readers
