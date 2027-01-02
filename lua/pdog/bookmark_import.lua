-- Importing bookmarks, as actions: one for each browser, which asks for the profile and then reads its bookmarks once, and one for a file that a browser exported
-- (docs/bookmarks.md). Nothing of a browser is read or listed before its action is called: the profiles are looked for when the question for one is shown, and each
-- choice says which file choosing it reads.
--
--   bookmark_import.new(options) -> BookmarkImport; options:
--     importing: a bookmarks.bookmark_import Importing. browsers: those that there are actions for. path_of(at) -> the path on a disk of this computer, or nil
--     read_file(path) -> its bytes, or nil and why. shown(path) -> as a person reads it, such as with "~" for their folder
--   Browser: id: the action is "import_bookmarks_" and this. label: "Firefox". looked_in: where its profiles are, for the person
--     profiles() -> those that have bookmarks, each with a name and the path of the file that would be read
--     read(profile, told): its bookmarks (bookmarks.bookmark_source), read once
--   BookmarkImport:
--     actions_of(things, told) -> the actions. told: pdog.undoable_actions's Done. "import_bookmarks_file" is there for one file whose name ends in .html or .htm
--       Each takes back as one step. `profile` is the path of the file to read, and only one of those that the browser's profiles have is read
local doing = require("pdog.undoable_actions")
local exported = require("bookmarks.exported")
local finders = require("pdog.command_palette")
local importing = require("bookmarks.bookmark_import")
local invoking = require("actions.action")
local results = require("results")
local sources = require("bookmarks.bookmark_source")
local thing = require("pdog.resource")

local M = {}

--: local Thing = thing.Resource
--: Profile = {
--:   name = String,
--:   reads = String,
--: }
local Browser = {} --: is_interface(Browser)
Browser.id = {} --: is_interface_field(Browser.id, String)
Browser.label = {} --: is_interface_field(Browser.label, String)
Browser.looked_in = {} --: is_interface_field(Browser.looked_in, String)
function Browser.profiles()
	--: returns(List(Profile))
end
function Browser.read(browser_profile, on_bookmarks_read)
	--: is(browser_profile, Profile); is(on_bookmarks_read, results.ResultCallback(List(sources.Bookmark)))
	--: returns(results.Operation)
end
--: Options = {
--:   importing = importing.Importing,
--:   browsers = List(Browser),
--:   path_of = Function({ String }, { Optional(String) }),
--:   read_file = Function({ String }, { Optional(String), Optional(String) }),
--:   shown = Function({ String }, { String }),
--: }
--: is_data_type(Options)
--: BookmarkImport = { actions_of = Function({ List(Thing), doing.Done }, { List(invoking.Action) }) }

local function counted(count)
	--: is(count, Number)
	--: returns(String)
	return count == 1 and "1 bookmark" or count .. " bookmarks"
end

function M.new(o)
	--: is(o, Options)
	--: returns(BookmarkImport)

	local function bring(id, said, bookmarks, told, finish)
		--: is(id, String); is(said, String); is(bookmarks, List(sources.Bookmark)); is(told, doing.Done); is(finish, Function({}, {}))
		--: returns()
		o.importing.run(id, said, bookmarks, function(done)
			if done.discriminator ~= "done" then
				told(nil, "Can't import bookmarks from " .. said .. ": " .. results.error_message_from_result(done))
				return finish()
			end
			local added, changed, step = done.value.added, done.value.changed_count, done.value.undoable_change
			if not step then
				told(nil, "No new bookmarks in " .. said)
				return finish()
			end
			local text = "import " .. counted(added) .. " from " .. said
			if added == 0 then text = "update " .. counted(changed) .. " from " .. said
			elseif changed > 0 then text = "import " .. added .. " new and " .. changed .. " changed bookmarks from " .. said end
			told({ text = text, back = step.undo, forth = step.redo }, "")
			finish()
		end)
	end

	local function of_browser(browser, told)
		--: is(browser, Browser); is(told, doing.Done)
		--: returns(invoking.Action)
		local function choices(words)
			--: is(words, String)
			--: returns(List(invoking.ParameterChoice))
			local out = {} --: is(out, List(invoking.ParameterChoice))
			local all = browser.profiles()
			for _, one in ipairs(all) do
				local note = "Reads " .. o.shown(one.reads)
				if finders.matches(one.name .. " " .. note, words) then out[#out + 1] = { value = one.reads, label = one.name, secondary_text = note } end
			end
			if #all == 0 then out[1] = { value = "", label = "No profiles with bookmarks", secondary_text = "Looked in " .. browser.looked_in } end
			return out
		end
		local action = { id = "import_bookmarks_" .. browser.id, required_parameters = { { name = "profile", value_type = "browser profile", label = "Profile to read", choices = {}, list_choices_for_input = choices } }, run = function(given, context)
			local reads = given.profile
			local profile = nil --: is(profile, Optional(Profile))
			if type(reads) ~= "string" or reads == "" then return context.finish() end
			for _, one in ipairs(browser.profiles()) do if one.reads == reads then profile = one end end
			if not profile then return context.finish() end
			local said = browser.label .. " (" .. profile.name .. ")"
			browser.read(profile, function(read)
				if read.discriminator ~= "done" then
					told(nil, "Can't import bookmarks from " .. said .. ": " .. results.error_message_from_result(read))
					return context.finish()
				end
				bring(browser.id .. ":" .. reads, said, read.value, told, context.finish)
			end)
		end } --: is(action, invoking.Action)
		return action
	end

	local function actions_of(things, told)
		--: is(things, List(Thing)); is(told, doing.Done)
		--: returns(List(invoking.Action))
		local out = {} --: is(out, List(invoking.Action))
		for _, browser in ipairs(o.browsers) do out[#out + 1] = of_browser(browser, told) end
		local only = things[1]
		local path = #things == 1 and only and o.path_of(only.address) or nil
		if only and path and (only.name:lower():find("%.html$") or only.name:lower():find("%.htm$")) then
			local name = only.name
			out[#out + 1] = { id = "import_bookmarks_file", required_parameters = {}, run = function(_, context)
				local text, why = o.read_file(path)
				local bookmarks, trouble = nil, why --: is(bookmarks, Optional(List(sources.Bookmark)))
				if text then bookmarks, trouble = exported.read(text) end
				if not bookmarks then
					told(nil, "Can't import bookmarks from “" .. name .. "”: " .. (trouble or "it can't be read"))
					return context.finish()
				end
				bring("file:" .. path, name, bookmarks, told, context.finish)
			end }
		end
		return out
	end

	local own = { actions_of = actions_of } --: is(own, BookmarkImport)
	return own
end

return M
