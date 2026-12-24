-- What everything is called in JavaScript.
--
-- Names stay as they are in the Lua. Whoever wants others changes `names.local_name` and `names.field`, which all go through;
-- the names of fields are also those of the data that is saved and sent.
--
-- A binding is something that has a name: { name, uses, js? }. A scope is { outer?, own = binding[], uses = { [binding] = true } }.
--   names.scope(outer?) -> scope
--   names.bind(scope, name) -> binding, declared in this scope
--   names.use(scope, binding): it is used there, so nothing between there and its declaration may take its name
--   names.settle(scope): gives each binding in it and in the scopes inside its `js`, so that none hides one that is used
local names = {}

local RESERVED = {}
for word in ([[break case catch class const continue debugger default delete do else enum export extends false finally for
	function if implements import in instanceof interface let new null package private protected public return static super
	switch this throw true try typeof var void while with yield await async undefined NaN Infinity eval arguments]]):gmatch("%S+") do
	RESERVED[word] = true
end
-- What the output uses of JavaScript's own.
local GLOBALS = {}
for word in ("Map Set Math String Number Error"):gmatch("%S+") do
	GLOBALS[word] = true
end

function names.local_name(name)
	return name
end
function names.field(name)
	return name
end
function names.is_word(name)
	return name:find("^[%a_$][%w_$]*$") ~= nil
end
-- Whether something can be declared under this name.
function names.is_free(name)
	return names.is_word(name) and not RESERVED[name]
end

function names.scope(outer)
	local scope = { outer = outer, own = {}, uses = {}, inside = {} }
	if outer then
		outer.inside[#outer.inside + 1] = scope
	end
	return scope
end

function names.bind(scope, name)
	local binding = { name = names.local_name(name), scope = scope }
	scope.own[#scope.own + 1] = binding
	return binding
end

function names.use(scope, binding)
	local at = scope
	while at and at ~= binding.scope do
		at.uses[binding] = true
		at = at.outer
	end
	binding.is_used = true
end

function names.settle(scope)
	local taken = {}
	for binding in pairs(scope.uses) do
		taken[binding.js] = true
	end
	for _, binding in ipairs(scope.own) do
		local base = binding.name
		if RESERVED[base] or GLOBALS[base] then
			base = base .. "_"
		end
		local js, count = base, 1
		while taken[js] do
			count = count + 1
			js = base .. count
		end
		binding.js = js
		taken[js] = true
	end
	for _, inner in ipairs(scope.inside) do
		names.settle(inner)
	end
end

return names
