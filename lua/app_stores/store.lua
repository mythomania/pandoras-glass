-- The interface for stores: searching for products and viewing them. Buying isn't supported: page_address is where users can do that.
--
--   Store: search(words, told): offers, best matches first
--   Offer: text: a line or two, or "". makers: who made it
--     price: nil: not for sale, or unknown. Price.amount: the current price, 0 if it's free. usual: the regular price, if it's currently reduced
--     look(told): gets its Details
--   Details: text: without markup. tags: categories, as named by the store. released: the release date as written by the store, or ""
--   store.findable(tools, store) -> a Findable. Stores can only be searched by text, so other searches fail. store.properties_of(offer) -> its properties, and the unread "text" from its Details
local amounts = require("money.amount")
local finding = require("search.searchable")
local property = require("search.property")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: Price = { amount = amounts.Amount, usual = Optional(amounts.Amount) }
--: Details = { text = results.Content(String), tags = List(String), released = String }
--: Offer = { title = String, text = String, makers = List(String), price = Optional(Price), page_address = String, look = results.ReadOnly(Function({ results.ResultCallback(Details) }, { Running })) }
--: Store = { name = String, search = results.ReadOnly(Function({ String, results.ResultCallback(results.ListPage(Offer)) }, { Running })) }

-- For implementations.
function M.details(text, tags, released)
	--: is(text, String)
	--: is(tags, List(String))
	--: is(released, String)
	--: returns(Details)
	return { text = text, tags = tags, released = released }
end

function M.properties_of(offer)
	--: is(offer, Offer)
	--: returns(List(property.Property), Optional(List(property.UnreadText)))
	local all, price = { property.create_title_property(offer.title) }, offer.price
	--: is(all, List(property.Property))
	if offer.text ~= "" then all[#all + 1] = property.create_note_property(offer.text) end
	for _, one in ipairs(offer.makers) do all[#all + 1] = property.create_person_property(one) end
	if price then all[#all + 1] = { discriminator = "number", name = "price " .. price.amount.currency, number = price.amount.units / 10 ^ price.amount.digits } end
	local text = { name = property.names.text, read = function(told)
		return offer.look(function(looked) if looked.discriminator == "done" then told(results.success(looked.value.text)) else told(looked) end end)
	end }
	--: is(text, property.UnreadText)
	return all, { text }
end

function M.findable(tools, store)
	--: is(tools, results.EventLoop)
	--: is(store, Store)
	--: returns(finding.SearchableSource(Offer))
	return { find_items = function(conditions, told)
		--: is(conditions, List(property.Condition))
		--: is(told, results.ResultCallback(results.ListPage(Offer)))
		local words, rest = {}, {}
		--: is(words, List(String)); is(rest, List(property.Condition))
		for _, one in ipairs(conditions) do
			local is_all_asked = false
			if one.discriminator == "text has" or one.discriminator == "text is" then
				words[#words + 1] = one.text
				-- Conditions without a property name are left to the store, because it searches more data than it returns.
				is_all_asked = one.discriminator == "text has" and not one.name
			else is_all_asked = false end
			if not is_all_asked then rest[#rest + 1] = one end
		end
		local asked = table.concat(words, " ")
		if not asked:find("%S") then return results.deliver_later(tools, told, results.failed("a store can only be searched for a text")) end
		return finding.create_searchable_from_requests(function(told_part) return store.search(asked, told_part) end, function(_, offer, _, next_) return next_(M.properties_of(offer)) end).find_items(rest, told)
	end }
end

return M
