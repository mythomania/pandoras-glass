-- Made by lua/commands/from_manuals/write_lua.lua from hledger.help, hledger print.help, hledger balance.help, hledger accounts.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfHledger = { is = "hledger", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHledger, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHledger)
		return { is = "hledger", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHledger))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hledger", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHledger)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ words.checked_text(value) }, {})
	end
	function command.conf(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--conf=" .. words.checked_text(value) }, {  })
	end
	function command.no_conf()
		--: returns(OfHledger)
		return made({ "--no-conf" }, {})
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--file=" .. words.checked_text(value) }, {  })
	end
	function command.rules(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--rules=" .. words.checked_text(value) }, {  })
	end
	function command.alias(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--alias=" .. words.checked_text(value) }, {  })
	end
	function command.auto()
		--: returns(OfHledger)
		return made({ "--auto" }, {})
	end
	function command.forecast(value)
		--: is(value, Optional(String))
		--: returns(OfHledger)
		if value then return made({ "--forecast=" .. words.checked_text(value) }, {  }) end return made({ "--forecast" }, {})
	end
	function command.ignore_assertions()
		--: returns(OfHledger)
		return made({ "--ignore-assertions" }, {})
	end
	function command.txn_balancing(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--txn-balancing=" .. words.checked_text(value) }, {  })
	end
	function command.infer_costs()
		--: returns(OfHledger)
		return made({ "--infer-costs" }, {})
	end
	function command.infer_equity()
		--: returns(OfHledger)
		return made({ "--infer-equity" }, {})
	end
	function command.infer_market_prices()
		--: returns(OfHledger)
		return made({ "--infer-market-prices" }, {})
	end
	function command.pivot(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--pivot=" .. words.checked_text(value) }, {  })
	end
	function command.strict()
		--: returns(OfHledger)
		return made({ "--strict" }, {})
	end
	function command.verbose_tags()
		--: returns(OfHledger)
		return made({ "--verbose-tags" }, {})
	end
	function command.begin(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--begin=" .. words.checked_text(value) }, {  })
	end
	function command.end_(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--end=" .. words.checked_text(value) }, {  })
	end
	function command.daily()
		--: returns(OfHledger)
		return made({ "--daily" }, {})
	end
	function command.weekly()
		--: returns(OfHledger)
		return made({ "--weekly" }, {})
	end
	function command.monthly()
		--: returns(OfHledger)
		return made({ "--monthly" }, {})
	end
	function command.quarterly()
		--: returns(OfHledger)
		return made({ "--quarterly" }, {})
	end
	function command.yearly()
		--: returns(OfHledger)
		return made({ "--yearly" }, {})
	end
	function command.period(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--period=" .. words.checked_text(value) }, {  })
	end
	function command.today(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--today=" .. words.checked_text(value) }, {  })
	end
	function command.date2()
		--: returns(OfHledger)
		return made({ "--date2" }, {})
	end
	function command.unmarked()
		--: returns(OfHledger)
		return made({ "--unmarked" }, {})
	end
	function command.pending()
		--: returns(OfHledger)
		return made({ "--pending" }, {})
	end
	function command.cleared()
		--: returns(OfHledger)
		return made({ "--cleared" }, {})
	end
	function command.real()
		--: returns(OfHledger)
		return made({ "--real" }, {})
	end
	function command.empty()
		--: returns(OfHledger)
		return made({ "--empty" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--depth=" .. words.checked_text(value) }, {  })
	end
	function command.cost()
		--: returns(OfHledger)
		return made({ "--cost" }, {})
	end
	function command.market()
		--: returns(OfHledger)
		return made({ "--market" }, {})
	end
	function command.exchange(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--exchange=" .. words.checked_text(value) }, {  })
	end
	function command.value(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--value=" .. words.checked_text(value) }, {  })
	end
	function command.commodity_style(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--commodity-style=" .. words.checked_text(value) }, {  })
	end
	function command.pretty(value)
		--: is(value, Optional(String))
		--: returns(OfHledger)
		if value then return made({ "--pretty=" .. words.checked_text(value) }, {  }) end return made({ "--pretty" }, {})
	end
	function command.help()
		--: returns(OfHledger)
		return made({ "--help" }, {})
	end
	function command.tldr()
		--: returns(OfHledger)
		return made({ "--tldr" }, {})
	end
	function command.info()
		--: returns(OfHledger)
		return made({ "--info" }, {})
	end
	function command.man()
		--: returns(OfHledger)
		return made({ "--man" }, {})
	end
	function command.version()
		--: returns(OfHledger)
		return made({ "--version" }, {})
	end
	function command.debug(value)
		--: is(value, Optional(String))
		--: returns(OfHledger)
		if value then return made({ "--debug=" .. words.checked_text(value) }, {  }) end return made({ "--debug" }, {})
	end
	function command.pager(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--pager=" .. words.checked_text(value) }, {  })
	end
	function command.color(value)
		--: is(value, String)
		--: returns(OfHledger)
		return made({ "--color=" .. words.checked_text(value) }, {  })
	end
	function command.colour()
		--: returns(OfHledger)
		return made({ "--colour" }, {})
	end
	M.itself = command
end

--: OfHledgerAccounts = { is = "hledger accounts", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHledgerAccounts, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHledgerAccounts)
		return { is = "hledger accounts", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHledgerAccounts))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hledger", { "accounts" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHledgerAccounts)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ words.checked_text(value) }, {})
	end
	function command.used()
		--: returns(OfHledgerAccounts)
		return made({ "--used" }, {})
	end
	function command.declared()
		--: returns(OfHledgerAccounts)
		return made({ "--declared" }, {})
	end
	function command.undeclared()
		--: returns(OfHledgerAccounts)
		return made({ "--undeclared" }, {})
	end
	function command.unused()
		--: returns(OfHledgerAccounts)
		return made({ "--unused" }, {})
	end
	function command.find()
		--: returns(OfHledgerAccounts)
		return made({ "--find" }, {})
	end
	function command.directives()
		--: returns(OfHledgerAccounts)
		return made({ "--directives" }, {})
	end
	function command.locations()
		--: returns(OfHledgerAccounts)
		return made({ "--locations" }, {})
	end
	function command.types()
		--: returns(OfHledgerAccounts)
		return made({ "--types" }, {})
	end
	function command.flat()
		--: returns(OfHledgerAccounts)
		return made({ "--flat" }, {})
	end
	function command.tree()
		--: returns(OfHledgerAccounts)
		return made({ "--tree" }, {})
	end
	function command.drop(value)
		--: is(value, Number)
		--: returns(OfHledgerAccounts)
		return made({ "--drop=" .. words.text_from_number(value) }, {  })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--file=" .. words.checked_text(value) }, {  })
	end
	function command.rules(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--rules=" .. words.checked_text(value) }, {  })
	end
	function command.alias(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--alias=" .. words.checked_text(value) }, {  })
	end
	function command.auto()
		--: returns(OfHledgerAccounts)
		return made({ "--auto" }, {})
	end
	function command.forecast(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerAccounts)
		if value then return made({ "--forecast=" .. words.checked_text(value) }, {  }) end return made({ "--forecast" }, {})
	end
	function command.ignore_assertions()
		--: returns(OfHledgerAccounts)
		return made({ "--ignore-assertions" }, {})
	end
	function command.txn_balancing(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--txn-balancing=" .. words.checked_text(value) }, {  })
	end
	function command.infer_costs()
		--: returns(OfHledgerAccounts)
		return made({ "--infer-costs" }, {})
	end
	function command.infer_equity()
		--: returns(OfHledgerAccounts)
		return made({ "--infer-equity" }, {})
	end
	function command.infer_market_prices()
		--: returns(OfHledgerAccounts)
		return made({ "--infer-market-prices" }, {})
	end
	function command.pivot(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--pivot=" .. words.checked_text(value) }, {  })
	end
	function command.strict()
		--: returns(OfHledgerAccounts)
		return made({ "--strict" }, {})
	end
	function command.verbose_tags()
		--: returns(OfHledgerAccounts)
		return made({ "--verbose-tags" }, {})
	end
	function command.begin(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--begin=" .. words.checked_text(value) }, {  })
	end
	function command.end_(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--end=" .. words.checked_text(value) }, {  })
	end
	function command.daily()
		--: returns(OfHledgerAccounts)
		return made({ "--daily" }, {})
	end
	function command.weekly()
		--: returns(OfHledgerAccounts)
		return made({ "--weekly" }, {})
	end
	function command.monthly()
		--: returns(OfHledgerAccounts)
		return made({ "--monthly" }, {})
	end
	function command.quarterly()
		--: returns(OfHledgerAccounts)
		return made({ "--quarterly" }, {})
	end
	function command.yearly()
		--: returns(OfHledgerAccounts)
		return made({ "--yearly" }, {})
	end
	function command.period(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--period=" .. words.checked_text(value) }, {  })
	end
	function command.today(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--today=" .. words.checked_text(value) }, {  })
	end
	function command.date2()
		--: returns(OfHledgerAccounts)
		return made({ "--date2" }, {})
	end
	function command.unmarked()
		--: returns(OfHledgerAccounts)
		return made({ "--unmarked" }, {})
	end
	function command.pending()
		--: returns(OfHledgerAccounts)
		return made({ "--pending" }, {})
	end
	function command.cleared()
		--: returns(OfHledgerAccounts)
		return made({ "--cleared" }, {})
	end
	function command.real()
		--: returns(OfHledgerAccounts)
		return made({ "--real" }, {})
	end
	function command.empty()
		--: returns(OfHledgerAccounts)
		return made({ "--empty" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--depth=" .. words.checked_text(value) }, {  })
	end
	function command.cost()
		--: returns(OfHledgerAccounts)
		return made({ "--cost" }, {})
	end
	function command.market()
		--: returns(OfHledgerAccounts)
		return made({ "--market" }, {})
	end
	function command.exchange(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--exchange=" .. words.checked_text(value) }, {  })
	end
	function command.value(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--value=" .. words.checked_text(value) }, {  })
	end
	function command.commodity_style(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--commodity-style=" .. words.checked_text(value) }, {  })
	end
	function command.pretty(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerAccounts)
		if value then return made({ "--pretty=" .. words.checked_text(value) }, {  }) end return made({ "--pretty" }, {})
	end
	function command.help()
		--: returns(OfHledgerAccounts)
		return made({ "--help" }, {})
	end
	function command.tldr()
		--: returns(OfHledgerAccounts)
		return made({ "--tldr" }, {})
	end
	function command.info()
		--: returns(OfHledgerAccounts)
		return made({ "--info" }, {})
	end
	function command.man()
		--: returns(OfHledgerAccounts)
		return made({ "--man" }, {})
	end
	function command.version()
		--: returns(OfHledgerAccounts)
		return made({ "--version" }, {})
	end
	function command.debug(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerAccounts)
		if value then return made({ "--debug=" .. words.checked_text(value) }, {  }) end return made({ "--debug" }, {})
	end
	function command.pager(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--pager=" .. words.checked_text(value) }, {  })
	end
	function command.color(value)
		--: is(value, String)
		--: returns(OfHledgerAccounts)
		return made({ "--color=" .. words.checked_text(value) }, {  })
	end
	function command.colour()
		--: returns(OfHledgerAccounts)
		return made({ "--colour" }, {})
	end
	M.accounts = command
end

--: OfHledgerBalance = { is = "hledger balance", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHledgerBalance, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHledgerBalance)
		return { is = "hledger balance", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHledgerBalance))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hledger", { "balance" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHledgerBalance)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ words.checked_text(value) }, {})
	end
	function command.sum()
		--: returns(OfHledgerBalance)
		return made({ "--sum" }, {})
	end
	function command.valuechange()
		--: returns(OfHledgerBalance)
		return made({ "--valuechange" }, {})
	end
	function command.gain()
		--: returns(OfHledgerBalance)
		return made({ "--gain" }, {})
	end
	function command.budget(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerBalance)
		if value then return made({ "--budget=" .. words.checked_text(value) }, {  }) end return made({ "--budget" }, {})
	end
	function command.count()
		--: returns(OfHledgerBalance)
		return made({ "--count" }, {})
	end
	function command.change()
		--: returns(OfHledgerBalance)
		return made({ "--change" }, {})
	end
	function command.cumulative()
		--: returns(OfHledgerBalance)
		return made({ "--cumulative" }, {})
	end
	function command.historical()
		--: returns(OfHledgerBalance)
		return made({ "--historical" }, {})
	end
	function command.flat()
		--: returns(OfHledgerBalance)
		return made({ "--flat" }, {})
	end
	function command.tree()
		--: returns(OfHledgerBalance)
		return made({ "--tree" }, {})
	end
	function command.drop(value)
		--: is(value, Number)
		--: returns(OfHledgerBalance)
		return made({ "--drop=" .. words.text_from_number(value) }, {  })
	end
	function command.declared()
		--: returns(OfHledgerBalance)
		return made({ "--declared" }, {})
	end
	function command.average()
		--: returns(OfHledgerBalance)
		return made({ "--average" }, {})
	end
	function command.row_total()
		--: returns(OfHledgerBalance)
		return made({ "--row-total" }, {})
	end
	function command.summary_only()
		--: returns(OfHledgerBalance)
		return made({ "--summary-only" }, {})
	end
	function command.no_total()
		--: returns(OfHledgerBalance)
		return made({ "--no-total" }, {})
	end
	function command.no_elide()
		--: returns(OfHledgerBalance)
		return made({ "--no-elide" }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--format=" .. words.checked_text(value) }, {  })
	end
	function command.sort_amount()
		--: returns(OfHledgerBalance)
		return made({ "--sort-amount" }, {})
	end
	function command.percent()
		--: returns(OfHledgerBalance)
		return made({ "--percent" }, {})
	end
	function command.related()
		--: returns(OfHledgerBalance)
		return made({ "--related" }, {})
	end
	function command.invert()
		--: returns(OfHledgerBalance)
		return made({ "--invert" }, {})
	end
	function command.transpose()
		--: returns(OfHledgerBalance)
		return made({ "--transpose" }, {})
	end
	function command.layout(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--layout=" .. words.checked_text(value) }, {  })
	end
	function command.base_url(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--base-url=" .. words.checked_text(value) }, {  })
	end
	function command.output_format(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--output-format=" .. words.checked_text(value) }, {  })
	end
	function command.output_file(value)
		--: is(value, Place)
		--: returns(OfHledgerBalance)
		return made({ "--output-file=" .. value.path }, { value })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--file=" .. words.checked_text(value) }, {  })
	end
	function command.rules(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--rules=" .. words.checked_text(value) }, {  })
	end
	function command.alias(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--alias=" .. words.checked_text(value) }, {  })
	end
	function command.auto()
		--: returns(OfHledgerBalance)
		return made({ "--auto" }, {})
	end
	function command.forecast(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerBalance)
		if value then return made({ "--forecast=" .. words.checked_text(value) }, {  }) end return made({ "--forecast" }, {})
	end
	function command.ignore_assertions()
		--: returns(OfHledgerBalance)
		return made({ "--ignore-assertions" }, {})
	end
	function command.txn_balancing(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--txn-balancing=" .. words.checked_text(value) }, {  })
	end
	function command.infer_costs()
		--: returns(OfHledgerBalance)
		return made({ "--infer-costs" }, {})
	end
	function command.infer_equity()
		--: returns(OfHledgerBalance)
		return made({ "--infer-equity" }, {})
	end
	function command.infer_market_prices()
		--: returns(OfHledgerBalance)
		return made({ "--infer-market-prices" }, {})
	end
	function command.pivot(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--pivot=" .. words.checked_text(value) }, {  })
	end
	function command.strict()
		--: returns(OfHledgerBalance)
		return made({ "--strict" }, {})
	end
	function command.verbose_tags()
		--: returns(OfHledgerBalance)
		return made({ "--verbose-tags" }, {})
	end
	function command.begin(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--begin=" .. words.checked_text(value) }, {  })
	end
	function command.end_(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--end=" .. words.checked_text(value) }, {  })
	end
	function command.daily()
		--: returns(OfHledgerBalance)
		return made({ "--daily" }, {})
	end
	function command.weekly()
		--: returns(OfHledgerBalance)
		return made({ "--weekly" }, {})
	end
	function command.monthly()
		--: returns(OfHledgerBalance)
		return made({ "--monthly" }, {})
	end
	function command.quarterly()
		--: returns(OfHledgerBalance)
		return made({ "--quarterly" }, {})
	end
	function command.yearly()
		--: returns(OfHledgerBalance)
		return made({ "--yearly" }, {})
	end
	function command.period(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--period=" .. words.checked_text(value) }, {  })
	end
	function command.today(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--today=" .. words.checked_text(value) }, {  })
	end
	function command.date2()
		--: returns(OfHledgerBalance)
		return made({ "--date2" }, {})
	end
	function command.unmarked()
		--: returns(OfHledgerBalance)
		return made({ "--unmarked" }, {})
	end
	function command.pending()
		--: returns(OfHledgerBalance)
		return made({ "--pending" }, {})
	end
	function command.cleared()
		--: returns(OfHledgerBalance)
		return made({ "--cleared" }, {})
	end
	function command.real()
		--: returns(OfHledgerBalance)
		return made({ "--real" }, {})
	end
	function command.empty()
		--: returns(OfHledgerBalance)
		return made({ "--empty" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--depth=" .. words.checked_text(value) }, {  })
	end
	function command.cost()
		--: returns(OfHledgerBalance)
		return made({ "--cost" }, {})
	end
	function command.market()
		--: returns(OfHledgerBalance)
		return made({ "--market" }, {})
	end
	function command.exchange(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--exchange=" .. words.checked_text(value) }, {  })
	end
	function command.value(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--value=" .. words.checked_text(value) }, {  })
	end
	function command.commodity_style(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--commodity-style=" .. words.checked_text(value) }, {  })
	end
	function command.pretty(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerBalance)
		if value then return made({ "--pretty=" .. words.checked_text(value) }, {  }) end return made({ "--pretty" }, {})
	end
	function command.help()
		--: returns(OfHledgerBalance)
		return made({ "--help" }, {})
	end
	function command.tldr()
		--: returns(OfHledgerBalance)
		return made({ "--tldr" }, {})
	end
	function command.info()
		--: returns(OfHledgerBalance)
		return made({ "--info" }, {})
	end
	function command.man()
		--: returns(OfHledgerBalance)
		return made({ "--man" }, {})
	end
	function command.version()
		--: returns(OfHledgerBalance)
		return made({ "--version" }, {})
	end
	function command.debug(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerBalance)
		if value then return made({ "--debug=" .. words.checked_text(value) }, {  }) end return made({ "--debug" }, {})
	end
	function command.pager(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--pager=" .. words.checked_text(value) }, {  })
	end
	function command.color(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "--color=" .. words.checked_text(value) }, {  })
	end
	function command.colour()
		--: returns(OfHledgerBalance)
		return made({ "--colour" }, {})
	end
	function command._11_00(value)
		--: is(value, String)
		--: returns(OfHledgerBalance)
		return made({ "-11.00", words.checked_text(value) }, {  })
	end
	M.balance = command
end

--: OfHledgerPrint = { is = "hledger print", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfHledgerPrint, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfHledgerPrint)
		return { is = "hledger print", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfHledgerPrint))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("hledger", { "print" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfHledgerPrint)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ words.checked_text(value) }, {})
	end
	function command.explicit()
		--: returns(OfHledgerPrint)
		return made({ "--explicit" }, {})
	end
	function command.invert()
		--: returns(OfHledgerPrint)
		return made({ "--invert" }, {})
	end
	function command.locations()
		--: returns(OfHledgerPrint)
		return made({ "--locations" }, {})
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--match=" .. words.checked_text(value) }, {  })
	end
	function command.new()
		--: returns(OfHledgerPrint)
		return made({ "--new" }, {})
	end
	function command.round(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--round=" .. words.checked_text(value) }, {  })
	end
	function command.base_url(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--base-url=" .. words.checked_text(value) }, {  })
	end
	function command.output_format(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--output-format=" .. words.checked_text(value) }, {  })
	end
	function command.output_file(value)
		--: is(value, Place)
		--: returns(OfHledgerPrint)
		return made({ "--output-file=" .. value.path }, { value })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--file=" .. words.checked_text(value) }, {  })
	end
	function command.rules(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--rules=" .. words.checked_text(value) }, {  })
	end
	function command.alias(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--alias=" .. words.checked_text(value) }, {  })
	end
	function command.auto()
		--: returns(OfHledgerPrint)
		return made({ "--auto" }, {})
	end
	function command.forecast(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerPrint)
		if value then return made({ "--forecast=" .. words.checked_text(value) }, {  }) end return made({ "--forecast" }, {})
	end
	function command.ignore_assertions()
		--: returns(OfHledgerPrint)
		return made({ "--ignore-assertions" }, {})
	end
	function command.txn_balancing(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--txn-balancing=" .. words.checked_text(value) }, {  })
	end
	function command.infer_costs()
		--: returns(OfHledgerPrint)
		return made({ "--infer-costs" }, {})
	end
	function command.infer_equity()
		--: returns(OfHledgerPrint)
		return made({ "--infer-equity" }, {})
	end
	function command.infer_market_prices()
		--: returns(OfHledgerPrint)
		return made({ "--infer-market-prices" }, {})
	end
	function command.pivot(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--pivot=" .. words.checked_text(value) }, {  })
	end
	function command.strict()
		--: returns(OfHledgerPrint)
		return made({ "--strict" }, {})
	end
	function command.verbose_tags()
		--: returns(OfHledgerPrint)
		return made({ "--verbose-tags" }, {})
	end
	function command.begin(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--begin=" .. words.checked_text(value) }, {  })
	end
	function command.end_(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--end=" .. words.checked_text(value) }, {  })
	end
	function command.daily()
		--: returns(OfHledgerPrint)
		return made({ "--daily" }, {})
	end
	function command.weekly()
		--: returns(OfHledgerPrint)
		return made({ "--weekly" }, {})
	end
	function command.monthly()
		--: returns(OfHledgerPrint)
		return made({ "--monthly" }, {})
	end
	function command.quarterly()
		--: returns(OfHledgerPrint)
		return made({ "--quarterly" }, {})
	end
	function command.yearly()
		--: returns(OfHledgerPrint)
		return made({ "--yearly" }, {})
	end
	function command.period(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--period=" .. words.checked_text(value) }, {  })
	end
	function command.today(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--today=" .. words.checked_text(value) }, {  })
	end
	function command.date2()
		--: returns(OfHledgerPrint)
		return made({ "--date2" }, {})
	end
	function command.unmarked()
		--: returns(OfHledgerPrint)
		return made({ "--unmarked" }, {})
	end
	function command.pending()
		--: returns(OfHledgerPrint)
		return made({ "--pending" }, {})
	end
	function command.cleared()
		--: returns(OfHledgerPrint)
		return made({ "--cleared" }, {})
	end
	function command.real()
		--: returns(OfHledgerPrint)
		return made({ "--real" }, {})
	end
	function command.empty()
		--: returns(OfHledgerPrint)
		return made({ "--empty" }, {})
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--depth=" .. words.checked_text(value) }, {  })
	end
	function command.cost()
		--: returns(OfHledgerPrint)
		return made({ "--cost" }, {})
	end
	function command.market()
		--: returns(OfHledgerPrint)
		return made({ "--market" }, {})
	end
	function command.exchange(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--exchange=" .. words.checked_text(value) }, {  })
	end
	function command.value(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--value=" .. words.checked_text(value) }, {  })
	end
	function command.commodity_style(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--commodity-style=" .. words.checked_text(value) }, {  })
	end
	function command.pretty(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerPrint)
		if value then return made({ "--pretty=" .. words.checked_text(value) }, {  }) end return made({ "--pretty" }, {})
	end
	function command.help()
		--: returns(OfHledgerPrint)
		return made({ "--help" }, {})
	end
	function command.tldr()
		--: returns(OfHledgerPrint)
		return made({ "--tldr" }, {})
	end
	function command.info()
		--: returns(OfHledgerPrint)
		return made({ "--info" }, {})
	end
	function command.man()
		--: returns(OfHledgerPrint)
		return made({ "--man" }, {})
	end
	function command.version()
		--: returns(OfHledgerPrint)
		return made({ "--version" }, {})
	end
	function command.debug(value)
		--: is(value, Optional(String))
		--: returns(OfHledgerPrint)
		if value then return made({ "--debug=" .. words.checked_text(value) }, {  }) end return made({ "--debug" }, {})
	end
	function command.pager(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--pager=" .. words.checked_text(value) }, {  })
	end
	function command.color(value)
		--: is(value, String)
		--: returns(OfHledgerPrint)
		return made({ "--color=" .. words.checked_text(value) }, {  })
	end
	function command.colour()
		--: returns(OfHledgerPrint)
		return made({ "--colour" }, {})
	end
	M.print = command
end

return M
