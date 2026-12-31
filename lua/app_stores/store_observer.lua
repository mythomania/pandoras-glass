-- From lua/app_stores/store.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local store = require("app_stores.store")
local results = require("results")
local call_observer = require("call_observer")
local amount = require("money.amount")
local amount_observer = require("money.amount_observer")

--: Details = { text = call_observer.ObservedContent, tags = List(String), released = String }
--: Offer_look = { does = "store.Offer.look", on = store.Offer, result = Optional(results.Result(Details)) }
--: Store_search = { does = "store.Store.search", on = store.Store, given = String, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(store.Offer))) }
--: Call = OneOf(Offer_look, Store_search)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ "Details.text" }, { Boolean })) }
--: Visitor = { Offer = Optional(Function({ store.Offer }, {})), Store = Optional(Function({ store.Store }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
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
	--: returns(amount_observer.Watcher)
	return {  }
end
local function kind_amount_Amount(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(amount.Amount, amount.Amount))
	return amount_observer.kinds.Amount(amount_watcher(watcher))
end

function kinds.Price(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(store.Price, store.Price))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Price(value)
	--: is(value, store.Price)
	--: returns(String)
	return call_observer.format_record("Price", call_observer.format_field("amount", amount_observer.texts.Amount(value.amount)) .. call_observer.format_field("usual", call_observer.create_optional_formatter(amount_observer.texts.Amount)(value.usual)))
end

function kinds.Details(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(store.Details, Details))
	local function create_observed_value(value)
		--: is(value, store.Details)
		--: returns(Details)
		local own = { text = call_observer.create_content_wrapper(keeps(watcher, "Details.text")).create_observed_value(value.text), tags = value.tags, released = value.released } --: is(own, Details)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Details(value)
	--: is(value, Details)
	--: returns(String)
	return call_observer.format_record("Details", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("tags", call_observer.create_list_formatter(call_observer.quote_text)(value.tags)) .. call_observer.format_field("released", call_observer.quote_text(value.released)))
end

function kinds.Offer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(store.Offer, store.Offer))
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
			look = call_observer.wrap_async_function(own_look, kinds.Details(watcher), watcher.began, function(result)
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
	return call_observer.format_record("Offer", call_observer.format_field("title", call_observer.quote_text(value.title)) .. call_observer.format_field("text", call_observer.quote_text(value.text)) .. call_observer.format_field("makers", call_observer.create_list_formatter(call_observer.quote_text)(value.makers)) .. call_observer.format_field("price", call_observer.create_optional_formatter(texts.Price)(value.price)) .. call_observer.format_field("page_address", call_observer.quote_text(value.page_address)))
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
	--: returns(call_observer.ValueWrapper(store.Store, store.Store))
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
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_search(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Offer(watcher), watcher.began, function(part, result)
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
	return call_observer.format_record("Store", call_observer.format_field("name", call_observer.quote_text(value.name)))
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
		call_observer.walk_result(call_observer.walk_list_page(walks.Offer))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "store.Offer.look" then
		return texts.Offer(call.on) .. ": look()" .. call_observer.create_result_formatter(texts.Details)(call.result)
	else
		return texts.Store(call.on) .. ": search(" .. call_observer.quote_text(call.given) .. ", part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Offer))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
