-- Which packages a NixOS configuration names, read from its files as text. Nix is a language and this doesn't evaluate it: it finds the lists that are written
-- out for the options that install packages, and takes the entries that are plain names. docs/software.md, "The NixOS configuration", says what that leaves out.
--
--   read({ disk, root, built_unix_seconds }) -> Names, or nil where no configuration is found that the running system can have been built from
--     root: "" or a path that stands before all others. built_unix_seconds: when the running system came into the store; nil: not known
--   Names: system: the names in `environment.systemPackages`. by_user: by user name, those in `users.users.NAME.packages` and, with home-manager as a NixOS
--     module, `home-manager.users.NAME.home.packages`. A name is the last part of what is written ("pkgs.kdePackages.kate": "kate"), in lower case
--     undecided: how many entries were something else than a name (a call, an override, a package of a flake's input). files: what was read
--
-- Where the configuration is looked for:
--   /run/current-system/configuration.nix: the copy that NixOS keeps of the file the system was built from, where `system.copySystemConfiguration` is on
--   else /etc/nixos/flake.nix, else /etc/nixos/configuration.nix: what `nixos-rebuild` builds from unless told otherwise (nixos-rebuild(8))
-- From there, files are followed that are written as paths: in `imports = [ ... ]`, in a flake's `modules = [ ... ]`, and after `import`. A folder is its default.nix.
-- A configuration elsewhere (a flake in a home folder, given to nixos-rebuild by hand) isn't found: nothing on a running system records where it was built from.
--
-- A file of /etc/nixos that was changed after the system was built makes the whole answer nil: the system that runs was built from something else.
local sources = require("software.source")

local M = {}

--: Options = {
--:   disk = sources.Disk,
--:   root = String,
--:   built_unix_seconds = Optional(Number),
--: }
--: Names = {
--:   system = Set(String),
--:   by_user = Map(String, Set(String)),
--:   undecided = Number,
--:   files = List(String),
--: }
-- is: "name" (an identifier or a keyword), "text" (a string without ${}), "path", "sign" (one of = ; . { } [ ] ( ) and "${"), "other"
--: Token = {
--:   is = String,
--:   text = String,
--: }
-- An attribute set that is open. prefix: the option path that its attributes continue
--: Frame = {
--:   sign = String,
--:   prefix = List(String),
--: }
-- An attribute whose value is being read. deep: how many brackets were open where it began
--: Binding = {
--:   path = List(String),
--:   deep = Number,
--: }

-- Files followed at most, so that files that import each other end.
local MOST_FILES = 200
local COPIED, FOLDER = "/run/current-system/configuration.nix", "/etc/nixos"
local CLOSES = { ["{"] = "}", ["["] = "]", ["("] = ")", ["${"] = "}" } --: is(CLOSES, Map(String, String))

-- The tokens of Nix source (Nix manual, "Language constructs"), as far as finding lists of names needs them. A string with ${} in it is "other".
local function tokens_of(source)
	--: is(source, String)
	local out = {} --: is(out, List(Token))
	local at, size = 1, #source
	local function add(is, text)
		--: is(is, String); is(text, String)
		out[#out + 1] = { is = is, text = text }
	end
	--: is_function(add, { String, String }, {})
	while at <= size do
		local char = source:sub(at, at)
		local two = source:sub(at, at + 1)
		if char:find("%s") then at = at + 1
		elseif char == "#" then at = (source:find("\n", at, true) or size) + 1
		elseif two == "/*" then
			local _, last = source:find("*/", at + 2, true)
			at = (last or size) + 1
		elseif char == '"' then
			local to, is_plain = at + 1, true
			while to <= size do
				local one = source:sub(to, to)
				if one == "\\" then to = to + 2
				elseif one == '"' then break
				else
					if one == "$" and source:sub(to + 1, to + 1) == "{" then is_plain = false end
					to = to + 1
				end
			end
			add(is_plain and "text" or "other", source:sub(at + 1, to - 1))
			at = to + 1
		elseif two == "''" then
			-- Ends at '' that isn't ''' (an escaped ''), ''$ or ''\.
			local to = at + 2
			while to <= size do
				if source:sub(to, to + 1) == "''" then
					local after = source:sub(to + 2, to + 2)
					if after == "'" or after == "$" then to = to + 3 elseif after == "\\" then to = to + 4 else break end
				else to = to + 1 end
			end
			add("other", "")
			at = to + 2
		elseif two == "${" then
			add("sign", "${")
			at = at + 2
		else
			local path = source:match("^[%w._+~-]*/[%w._+/-]+", at)
			local name = source:match("^[%a_][%w_'-]*", at)
			-- "a/b" is a path, "a / b" a division; a name directly followed by "/" and more is a path.
			if path and path ~= "//" and not path:find("^//") then
				add("path", path)
				at = at + #path
			elseif name then
				add("name", name)
				at = at + #name
			elseif two == "==" or two == "!=" or two == "<=" or two == ">=" then
				add("other", two)
				at = at + 2
			elseif char:find("[=;.{}%[%]()]") then
				add("sign", char)
				at = at + 1
			else
				add("other", char)
				at = at + 1
			end
		end
	end
	return out
end
--: is_function(tokens_of, { String }, { List(Token) })

local function ends_with(path, ending)
	--: is(path, List(String)); is(ending, List(String))
	if #path < #ending then return false end
	for i, part in ipairs(ending) do if path[#path - #ending + i] ~= part then return false end end
	return true
end
--: is_function(ends_with, { List(String), List(String) }, { Boolean })

-- The user whose packages an option path lists; "": the system's; nil: it's another option.
local function target_of(path)
	--: is(path, List(String))
	local size = #path
	if ends_with(path, { "environment", "systemPackages" }) then return "" end
	local last, before, user = path[size], path[size - 1], nil --: is(user, Optional(String))
	if last == "packages" and before then
		local kind, parent = path[size - 2], path[size - 3]
		if (kind == "users" or kind == "extraUsers") and parent == "users" then user = before end
		if before == "home" and path[size - 3] == "users" and path[size - 4] == "home-manager" then user = path[size - 2] end
	end
	return user
end
--: is_function(target_of, { List(String) }, { Optional(String) })

function M.read(o)
	--: is(o, Options)
	local disk, root = o.disk, o.root
	local names = { system = {}, by_user = {}, undecided = 0, files = {} } --: is(names, Names)
	local seen = {} --: is(seen, Set(String))
	local is_newer = false
	local read = function(_, _) end --: is(read, Function({ String, List(String) }, {}))

	local function follow(from, written, prefix)
		--: is(from, String); is(written, String); is(prefix, List(String))
		if written:sub(1, 1) == "~" or written:sub(1, 1) == "<" then return end
		local folder = from:match("^(.*)/[^/]*$") or ""
		-- A file copied into the store was written beside the others of the configuration.
		if from == root .. COPIED then folder = root .. FOLDER end
		local path = written:sub(1, 1) == "/" and root .. written or folder .. "/" .. written
		if disk.kind(path) == "dir" then path = path .. "/default.nix" end
		read(path, prefix)
	end
	--: is_function(follow, { String, String, List(String) }, {})

	read = function(path, prefix)
		local real = disk.real(path)
		if not real or seen[real] or #names.files >= MOST_FILES then return end
		seen[real] = true
		local source = disk.read_file(real)
		if not source then return end
		names.files[#names.files + 1] = real
		local changed, built = disk.changed(real), o.built_unix_seconds
		if path ~= root .. COPIED and changed and built and changed > built then is_newer = true end
		local tokens = tokens_of(source)
		local open, bindings, withs = {}, {}, {} --: is(open, List(Frame)); is(bindings, List(Binding)); is(withs, List(Number))
		local at = 1

		local function prefix_now()
			local binding = bindings[#bindings]
			if binding and binding.deep == #open then return binding.path end
			for i = #open, 1, -1 do
				local frame = open[i]
				if frame and frame.sign == "{" then return frame.prefix end
			end
			return prefix
		end
		--: is_function(prefix_now, {}, { List(String) })

		-- Past the bracket that closes the one at `from`.
		local function skip(from)
			--: is(from, Number)
			local deep, i = 0, from
			while tokens[i] do
				local token = tokens[i]
				if token and token.is == "sign" then
					if CLOSES[token.text] then deep = deep + 1 elseif token.text == "}" or token.text == "]" or token.text == ")" then deep = deep - 1 end
				end
				i = i + 1
				if deep == 0 then break end
			end
			return i
		end
		--: is_function(skip, { Number }, { Number })

		-- The entries of the list that opens at `from`: names into `into`, paths followed if `follows`. Gives where the list ends.
		local function take_list(from, into, follows)
			--: is(from, Number); is(into, Optional(Set(String))); is(follows, Optional(List(String)))
			local i = from + 1
			while tokens[i] do
				local token = tokens[i]
				if not token then break end
				if token.is == "sign" and token.text == "]" then return i + 1 end
				if token.is == "sign" and CLOSES[token.text] then
					if into then names.undecided = names.undecided + 1 end
					i = skip(i)
				elseif token.is == "name" then
					local last, is_plain = token.text, true
					i = i + 1
					while true do
						local dot, part = tokens[i], tokens[i + 1]
						if not dot or dot.is ~= "sign" or dot.text ~= "." or not part then break end
						if part.is == "name" or part.is == "text" then last, i = part.text, i + 2
						else
							is_plain = false
							i = part.is == "sign" and CLOSES[part.text] and skip(i + 1) or i + 2
						end
					end
					if into then
						if is_plain then into[last:lower()] = true else names.undecided = names.undecided + 1 end
					end
				else
					if token.is == "path" and follows then follow(real, token.text, follows) elseif into and token.is ~= "sign" then names.undecided = names.undecided + 1 end
					i = i + 1
				end
			end
			return i
		end
		--: is_function(take_list, { Number, Optional(Set(String)), Optional(List(String)) }, { Number })

		while tokens[at] do
			local token = tokens[at]
			if not token then break end
			local binding = bindings[#bindings]
			local sign = token.is == "sign" and token.text or nil
			local after = tokens[at + 1]
			if token.is == "name" and token.text == "with" then
				withs[#withs + 1] = #open
				at = at + 1
			elseif token.is == "name" and token.text == "import" and after and after.is == "path" then
				follow(real, after.text, prefix_now())
				at = at + 2
			elseif token.is == "name" or token.is == "text" then
				-- An attribute path and "=": an attribute begins.
				local path, i = { token.text }, at + 1 --: is(path, List(String))
				while true do
					local dot, part = tokens[i], tokens[i + 1]
					if not dot or dot.is ~= "sign" or dot.text ~= "." or not part or (part.is ~= "name" and part.is ~= "text") then break end
					path[#path + 1], i = part.text, i + 2
				end
				local equals = tokens[i]
				if equals and equals.is == "sign" and equals.text == "=" and not (binding and binding.deep == #open) then
					local whole = {} --: is(whole, List(String))
					for _, part in ipairs(prefix_now()) do whole[#whole + 1] = part end
					for _, part in ipairs(path) do whole[#whole + 1] = part end
					bindings[#bindings + 1] = { path = whole, deep = #open }
					at = i + 1
				else at = at + 1 end
			elseif sign == "[" and binding then
				local target, last = target_of(binding.path), binding.path[#binding.path]
				if target == "" then at = take_list(at, names.system, nil)
				elseif target then
					local of_user = names.by_user[target] or {}
					names.by_user[target] = of_user
					at = take_list(at, of_user, nil)
				elseif last == "imports" then
					local inside = {} --: is(inside, List(String))
					for i = 1, #binding.path - 1 do inside[i] = binding.path[i] or "" end
					at = take_list(at, nil, inside)
				elseif last == "modules" then at = take_list(at, nil, {})
				else
					open[#open + 1] = { sign = "[", prefix = {} }
					at = at + 1
				end
			elseif sign and CLOSES[sign] then
				open[#open + 1] = { sign = sign, prefix = sign == "{" and prefix_now() or {} }
				at = at + 1
			elseif sign == "}" or sign == "]" or sign == ")" then
				open[#open] = nil
				while true do
					local last = bindings[#bindings]
					if not last or last.deep <= #open then break end
					bindings[#bindings] = nil
				end
				while (withs[#withs] or 0) > #open do withs[#withs] = nil end
				at = at + 1
			elseif sign == ";" then
				-- The ";" after `with x` doesn't end the attribute that it's in.
				if withs[#withs] == #open then withs[#withs] = nil
				elseif binding and binding.deep == #open then bindings[#bindings] = nil end
				at = at + 1
			else at = at + 1 end
		end
	end

	for _, path in ipairs({ root .. COPIED, root .. FOLDER .. "/flake.nix", root .. FOLDER .. "/configuration.nix" }) do
		if disk.kind(path) == "file" then
			read(path, {})
			break
		end
	end
	if #names.files == 0 or is_newer then return nil end
	return names
end
--: is_function(M.read, { Options }, { Optional(Names) })

return M
