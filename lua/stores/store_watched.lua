-- From lua/stores/store.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local store = require("stores.store")
local results = require("results")
local watching = require("watching")
local amount = require("money.amount")
local amount_watched = require("money.amount_watched")

--: Details = { text = watching.Content, tags = List(String), released = String }
--: Offer_look = { does = "store.Offer.look", on = store.Offer, result = Optional(results.Result(Details)) }
--: Store_search = { does = "store.Store.search", on = store.Store, given = String, part = Number, result = Optional(results.Result(watching.ObservedListPage(store.Offer))) }
--: Call = OneOf(Offer_look, Store_search)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ "Details.text" }, { Boolean })) }
--: Visitor = { Offer = Optional(Function({ store.Offer }, {})), Store = Optional(Function({ store.Store }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Offer_originals = weak_map() --: is(Offer_originals, Map(store.Offer, store.Offer))
local Store_originals = weak_map() --: is(Store_originals, Map(store.Store, store.Store))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Details.text")
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function amount_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(amount_watched.Watcher)
	return {  }
end
local function kind_amount_Amount(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(amount.Amount, amount.Amount))
	return amount_watched.kinds.Amount(amount_watcher(watcher))
end

function kinds.Price(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(store.Price, store.Price))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Price(value)
	--: is(value, store.Price)
	--: returns(String)
	return watching.fields("Price", watching.field("amount", amount_watched.texts.Amount(value.amount)) .. watching.field("usual", watching.optional_text(amount_watched.texts.Amount)(value.usual)))
end

function kinds.Details(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(store.Details, Details))
	local function create_observed_value(value)
		--: is(value, store.Details)
		--: returns(Details)
		local own = { text = watching.content(keeps(watcher, "Details.text")).create_observed_value(value.text), tags = value.tags, released = value.released } --: is(own, Details)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Details(value)
	--: is(value, Details)
	--: returns(String)
	return watching.fields("Details", watching.field("text", watching.content_text(value.text)) .. watching.field("tags", watching.list_text(watching.quoted)(value.tags)) .. watching.field("released", watching.quoted(value.released)))
end

function kinds.Offer(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(store.Offer, store.Offer))
	local function unwrap(value)
		--: is(value, store.Offer)
		--: returns(store.Offer)
		return Offer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, store.Offer)
		--: returns(store.Offer)
		local own_look = value.look
		local kept = {} --: is(kept, List(store.Offer))
		local function on() return kept[1] or value end
		local wrapped = {
			title = value.title,
			text = value.text,
			makers = value.makers,
			price = value.price,
			page_address = value.page_address,
			look = watching.wrap_async_function(own_look, kinds.Details(watcher), watcher.began, function(result)
				local call = { does = "store.Offer.look", on = on(), result = result } --: is(call, Offer_look)
				return call
			end),
		} --: is(wrapped, store.Offer)
		kept[1] = wrapped
		Offer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Offer(value)
	--: is(value, store.Offer)
	--: returns(String)
	return watching.fields("Offer", watching.field("title", watching.quoted(value.title)) .. watching.field("text", watching.quoted(value.text)) .. watching.field("makers", watching.list_text(watching.quoted)(value.makers)) .. watching.field("price", watching.optional_text(texts.Price)(value.price)) .. watching.field("page_address", watching.quoted(value.page_address)))
end
function walks.Offer(value, visitor)
	--: is(value, store.Offer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Offer
	if take then take(value) end
end

function kinds.Store(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(store.Store, store.Store))
	local function unwrap(value)
		--: is(value, store.Store)
		--: returns(store.Store)
		return Store_originals[value] or value
	end
	local function wrap(value)
		--: is(value, store.Store)
		--: returns(store.Store)
		local own_search = value.search
		local kept = {} --: is(kept, List(store.Store))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			search = function(given, told)
			local given_noted = watching.text.create_observed_value(given)
			return watching.wrap_list_function(function(own_told) return own_search(watching.text.unwrap(given), own_told) end, kinds.Offer(watcher), watcher.began, function(part, result)
				local call = { does = "store.Store.search", on = on(), given = given_noted, part = part, result = result } --: is(call, Store_search)
				return call
			end, 1)(told)
		end,
		} --: is(wrapped, store.Store)
		kept[1] = wrapped
		Store_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Store(value)
	--: is(value, store.Store)
	--: returns(String)
	return watching.fields("Store", watching.field("name", watching.quoted(value.name)))
end
function walks.Store(value, visitor)
	--: is(value, store.Store)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Store
	if take then take(value) end
end

function M.Offer(value, watcher)
	--: is(value, store.Offer)
	--: is(watcher, Watcher)
	--: returns(store.Offer)
	return kinds.Offer(watcher).wrap(value)
end

function M.Store(value, watcher)
	--: is(value, store.Store)
	--: is(watcher, Watcher)
	--: returns(store.Store)
	return kinds.Store(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "store.Offer.look" then
		walks.Offer(call.on, visitor)
	else
		walks.Store(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Offer))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "store.Offer.look" then
		return texts.Offer(call.on) .. ": look()" .. watching.result_text(texts.Details)(call.result)
	else
		return texts.Store(call.on) .. ": search(" .. watching.quoted(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Offer))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
