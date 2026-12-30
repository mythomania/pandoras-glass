-- From lua/games/game.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local game = require("games.game")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")
local folder = require("folders.folder")
local folder_observer = require("folders.folder_observer")
local people = require("people.people")
local people_observer = require("people.people_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "NewFile.content", "NewFileWriting.write", "NewPerson.notes", "Person.notes", "PersonChanges.notes", "Picture.content", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read", "Writing.write")
--: Play_wait_for_end = { does = "game.Play.wait_for_end", on = game.Play, result = Optional(results.Result(results.NoValue)) }
--: Play_quit = { does = "game.Play.quit", on = game.Play, result = Optional(results.Result(results.NoValue)) }
--: Game_launch = { does = "game.Game.launch", on = game.Game, result = Optional(results.Result(game.Play)) }
--: Game_list_plays = { does = "game.Game.list_plays", on = game.Game, result = Optional(results.Result(List(game.Play))) }
--: GameMetadata_read_cover = { does = "game.GameMetadata.read_cover", on = game.GameMetadata, result = Optional(results.Result(people_observer.Picture)) }
--: Mod_turn_on = { does = "game.Mod.turn_on", on = game.Mod, result = Optional(results.Result(game.Mod)) }
--: Mod_turn_off = { does = "game.Mod.turn_off", on = game.Mod, result = Optional(results.Result(game.Mod)) }
--: Language_choose = { does = "game.Language.choose", on = game.Language, given = Optional(String), result = Optional(results.Result(results.NoValue)) }
--: LaunchOption_choose = { does = "game.LaunchOption.choose", on = game.LaunchOption, result = Optional(results.Result(results.NoValue)) }
--: Entry_install = { does = "game.Entry.install", on = game.Entry, result = Optional(results.Result(results.NoValue)) }
--: Entry_uninstall = { does = "game.Entry.uninstall", on = game.Entry, result = Optional(results.Result(results.NoValue)) }
--: Entry_list_mods = { does = "game.Entry.list_mods", on = game.Entry, result = Optional(results.Result(List(game.Mod))) }
--: Library_list_games = { does = "game.Library.list_games", on = game.Library, result = Optional(results.Result(call_observer.ObservedWithDataLosses(List(game.Entry)))) }
--: Library_find_one = { does = "game.Library.find_one", on = game.Library, given = String, result = Optional(results.Result(Optional(game.Entry))) }
--: Call = OneOf(Play_wait_for_end, Play_quit, Game_launch, Game_list_plays, GameMetadata_read_cover, Mod_turn_on, Mod_turn_off, Language_choose, LaunchOption_choose, Entry_install, Entry_uninstall, Entry_list_mods, Library_list_games, Library_find_one, property_observer.Call, file_observer.Writing_write, file_observer.Writing_finish, file_observer.Writing_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_pieces, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, folder_observer.NewFileWriting_write, folder_observer.NewFileWriting_finish, folder_observer.NewFileWriting_cancel, folder_observer.PlacedFile_remove, folder_observer.PlacedFile_rename, folder_observer.PlacedFile_move_to, folder_observer.PlacedFile_make_separate, folder_observer.Folder_list, folder_observer.Folder_find_one, folder_observer.Folder_add_file, folder_observer.Folder_add_file_in_pieces, folder_observer.Folder_add_same_file, folder_observer.Folder_add_folder, folder_observer.Folder_add_link, folder_observer.Folder_follow_changes, folder_observer.Subfolder_remove_if_empty, folder_observer.Subfolder_rename, folder_observer.Subfolder_move_to, folder_observer.Subfolder_list, folder_observer.Subfolder_find_one, folder_observer.Subfolder_add_file, folder_observer.Subfolder_add_file_in_pieces, folder_observer.Subfolder_add_same_file, folder_observer.Subfolder_add_folder, folder_observer.Subfolder_add_link, folder_observer.Subfolder_follow_changes, folder_observer.Link_remove, folder_observer.OtherEntry_remove, folder_observer.SubfolderOnlyFields_remove_if_empty, folder_observer.SubfolderOnlyFields_rename, folder_observer.SubfolderOnlyFields_move_to, people_observer.Person_read_picture, people_observer.Person_change, people_observer.Person_remove, people_observer.AddressBook_list_people, people_observer.AddressBook_find_one, people_observer.AddressBook_add_person, people_observer.AddressBook_follow_changes, people_observer.AddressBook_remove_with_all_people, people_observer.AddressBookAccount_list_address_books, people_observer.AddressBookAccount_add_address_book)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Play = Optional(Function({ game.Play }, {})), Game = Optional(Function({ game.Game }, {})), GameMetadata = Optional(Function({ game.GameMetadata }, {})), Mod = Optional(Function({ game.Mod }, {})), Language = Optional(Function({ game.Language }, {})), LaunchOption = Optional(Function({ game.LaunchOption }, {})), Entry = Optional(Function({ game.Entry }, {})), Library = Optional(Function({ game.Library }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), NewFileWriting = Optional(Function({ folder.NewFileWriting }, {})), PlacedFile = Optional(Function({ folder.PlacedFile }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})), Person = Optional(Function({ people_observer.Person }, {})), AddressBook = Optional(Function({ people.AddressBook }, {})), AddressBookAccount = Optional(Function({ people.AddressBookAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Play_originals = weak_map() --: is(Play_originals, Map(game.Play, game.Play))
local Game_originals = weak_map() --: is(Game_originals, Map(game.Game, game.Game))
local GameMetadata_originals = weak_map() --: is(GameMetadata_originals, Map(game.GameMetadata, game.GameMetadata))
local Mod_originals = weak_map() --: is(Mod_originals, Map(game.Mod, game.Mod))
local Language_originals = weak_map() --: is(Language_originals, Map(game.Language, game.Language))
local LaunchOption_originals = weak_map() --: is(LaunchOption_originals, Map(game.LaunchOption, game.LaunchOption))
local Entry_originals = weak_map() --: is(Entry_originals, Map(game.Entry, game.Entry))
local Library_originals = weak_map() --: is(Library_originals, Map(game.Library, game.Library))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_observer.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(folder_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(folder_observer.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, NewFileWriting = visitor.NewFileWriting, PlacedFile = visitor.PlacedFile, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields }
end
local function walk_folder_Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	--: returns()
	folder_observer.walks.Folder(value, folder_visitor(visitor))
end
local function kind_folder_Folder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.Folder, folder.Folder))
	return folder_observer.kinds.Folder(folder_watcher(watcher))
end

local function people_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(people_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function people_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(people_observer.Visitor)
	return { Person = visitor.Person, AddressBook = visitor.AddressBook, AddressBookAccount = visitor.AddressBookAccount }
end
local function kind_people_Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(people.Picture, people_observer.Picture))
	return people_observer.kinds.Picture(people_watcher(watcher))
end

function kinds.Play(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(game.Play, game.Play))
	local function unwrap(value)
		--: is(value, game.Play)
		--: returns(game.Play)
		return Play_originals[value] or value
	end
	local function wrap(value)
		--: is(value, game.Play)
		--: returns(game.Play)
		local own_wait_for_end = value.wait_for_end
		local own_quit = value.quit
		local kept = {} --: is(kept, List(game.Play))
		local function on() return kept[1] or value end
		local wrapped = {
			wait_for_end = own_wait_for_end and call_observer.wrap_async_function(own_wait_for_end, call_observer.no_value, watcher.began, function(result)
				local call = { does = "game.Play.wait_for_end", on = on(), result = result } --: is(call, Play_wait_for_end)
				return call
			end) or nil,
			quit = own_quit and call_observer.wrap_async_function(own_quit, call_observer.no_value, watcher.began, function(result)
				local call = { does = "game.Play.quit", on = on(), result = result } --: is(call, Play_quit)
				return call
			end) or nil,
		} --: is(wrapped, game.Play)
		kept[1] = wrapped
		Play_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Play(_)
	--: is(_, game.Play)
	--: returns(String)
	return "Play"
end
function walks.Play(value, visitor)
	--: is(value, game.Play)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Play
	if take then take(value) end
end

function kinds.Game(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(game.Game, game.Game))
	local function unwrap(value)
		--: is(value, game.Game)
		--: returns(game.Game)
		return Game_originals[value] or value
	end
	local function wrap(value)
		--: is(value, game.Game)
		--: returns(game.Game)
		local own_launch = value.launch
		local own_list_plays = value.list_plays
		local kept = {} --: is(kept, List(game.Game))
		local function on() return kept[1] or value end
		local wrapped = {
			launch = call_observer.wrap_async_function(own_launch, kinds.Play(watcher), watcher.began, function(result)
				local call = { does = "game.Game.launch", on = on(), result = result } --: is(call, Game_launch)
				return call
			end),
			list_plays = own_list_plays and call_observer.wrap_async_function(own_list_plays, call_observer.list(kinds.Play(watcher)), watcher.began, function(result)
				local call = { does = "game.Game.list_plays", on = on(), result = result } --: is(call, Game_list_plays)
				return call
			end) or nil,
		} --: is(wrapped, game.Game)
		kept[1] = wrapped
		Game_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Game(_)
	--: is(_, game.Game)
	--: returns(String)
	return "Game"
end
function walks.Game(value, visitor)
	--: is(value, game.Game)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Game
	if take then take(value) end
end

function kinds.GameMetadata(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(game.GameMetadata, game.GameMetadata))
	local function unwrap(value)
		--: is(value, game.GameMetadata)
		--: returns(game.GameMetadata)
		return GameMetadata_originals[value] or value
	end
	local function wrap(value)
		--: is(value, game.GameMetadata)
		--: returns(game.GameMetadata)
		local own_read_cover = value.read_cover
		local kept = {} --: is(kept, List(game.GameMetadata))
		local function on() return kept[1] or value end
		local wrapped = {
			title = value.title,
			description = value.description,
			tags = value.tags,
			played_seconds = value.played_seconds,
			last_played_unix_seconds = value.last_played_unix_seconds,
			size_bytes = value.size_bytes,
			read_cover = own_read_cover and call_observer.wrap_async_function(own_read_cover, kind_people_Picture(watcher), watcher.began, function(result)
				local call = { does = "game.GameMetadata.read_cover", on = on(), result = result } --: is(call, GameMetadata_read_cover)
				return call
			end) or nil,
		} --: is(wrapped, game.GameMetadata)
		kept[1] = wrapped
		GameMetadata_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.GameMetadata(value)
	--: is(value, game.GameMetadata)
	--: returns(String)
	return call_observer.fields("GameMetadata", call_observer.field("title", call_observer.quoted(value.title)) .. call_observer.field("description", call_observer.quoted(value.description)) .. call_observer.field("tags", call_observer.list_text(call_observer.quoted)(value.tags)) .. call_observer.field("played_seconds", call_observer.optional_text(call_observer.number_text)(value.played_seconds)) .. call_observer.field("last_played_unix_seconds", call_observer.optional_text(call_observer.number_text)(value.last_played_unix_seconds)) .. call_observer.field("size_bytes", call_observer.optional_text(call_observer.number_text)(value.size_bytes)))
end
function walks.GameMetadata(value, visitor)
	--: is(value, game.GameMetadata)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.GameMetadata
	if take then take(value) end
end

function kinds.Mod(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(game.Mod, game.Mod))
	local function unwrap(value)
		--: is(value, game.Mod)
		--: returns(game.Mod)
		return Mod_originals[value] or value
	end
	local function wrap(value)
		--: is(value, game.Mod)
		--: returns(game.Mod)
		local own_turn_on = value.turn_on
		local own_turn_off = value.turn_off
		local kept = {} --: is(kept, List(game.Mod))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			description = value.description,
			is_on = value.is_on,
			turn_on = call_observer.wrap_async_function(own_turn_on, kinds.Mod(watcher), watcher.began, function(result)
				local call = { does = "game.Mod.turn_on", on = on(), result = result } --: is(call, Mod_turn_on)
				return call
			end),
			turn_off = call_observer.wrap_async_function(own_turn_off, kinds.Mod(watcher), watcher.began, function(result)
				local call = { does = "game.Mod.turn_off", on = on(), result = result } --: is(call, Mod_turn_off)
				return call
			end),
		} --: is(wrapped, game.Mod)
		kept[1] = wrapped
		Mod_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Mod(value)
	--: is(value, game.Mod)
	--: returns(String)
	return call_observer.fields("Mod", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("description", call_observer.quoted(value.description)) .. call_observer.field("is_on", call_observer.boolean_text(value.is_on)))
end
function walks.Mod(value, visitor)
	--: is(value, game.Mod)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Mod
	if take then take(value) end
end

function kinds.Language(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(game.Language, game.Language))
	local function unwrap(value)
		--: is(value, game.Language)
		--: returns(game.Language)
		return Language_originals[value] or value
	end
	local function wrap(value)
		--: is(value, game.Language)
		--: returns(game.Language)
		local own_choose = value.choose
		local kept = {} --: is(kept, List(game.Language))
		local function on() return kept[1] or value end
		local wrapped = {
			tag = value.tag,
			choose = own_choose and function(given, told)
			local given_noted = call_observer.optional(call_observer.text).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_choose(call_observer.optional(call_observer.text).unwrap(given), own_told) end, call_observer.no_value, watcher.began, function(result)
				local call = { does = "game.Language.choose", on = on(), given = given_noted, result = result } --: is(call, Language_choose)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, game.Language)
		kept[1] = wrapped
		Language_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Language(value)
	--: is(value, game.Language)
	--: returns(String)
	return call_observer.fields("Language", call_observer.field("tag", call_observer.optional_text(call_observer.quoted)(value.tag)))
end
function walks.Language(value, visitor)
	--: is(value, game.Language)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Language
	if take then take(value) end
end

function kinds.LaunchOption(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(game.LaunchOption, game.LaunchOption))
	local function unwrap(value)
		--: is(value, game.LaunchOption)
		--: returns(game.LaunchOption)
		return LaunchOption_originals[value] or value
	end
	local function wrap(value)
		--: is(value, game.LaunchOption)
		--: returns(game.LaunchOption)
		local own_choose = value.choose
		local kept = {} --: is(kept, List(game.LaunchOption))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_chosen = value.is_chosen,
			choose = call_observer.wrap_async_function(own_choose, call_observer.no_value, watcher.began, function(result)
				local call = { does = "game.LaunchOption.choose", on = on(), result = result } --: is(call, LaunchOption_choose)
				return call
			end),
		} --: is(wrapped, game.LaunchOption)
		kept[1] = wrapped
		LaunchOption_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.LaunchOption(value)
	--: is(value, game.LaunchOption)
	--: returns(String)
	return call_observer.fields("LaunchOption", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("is_chosen", call_observer.boolean_text(value.is_chosen)))
end
function walks.LaunchOption(value, visitor)
	--: is(value, game.LaunchOption)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.LaunchOption
	if take then take(value) end
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(game.Entry, game.Entry))
	local function unwrap(value)
		--: is(value, game.Entry)
		--: returns(game.Entry)
		return Entry_originals[value] or value
	end
	local function wrap(value)
		--: is(value, game.Entry)
		--: returns(game.Entry)
		local own_install = value.install
		local own_uninstall = value.uninstall
		local own_list_mods = value.list_mods
		local kept = {} --: is(kept, List(game.Entry))
		local function on() return kept[1] or value end
		local wrapped = {
			key = value.key,
			about = kinds.GameMetadata(watcher).wrap(value.about),
			game = call_observer.optional(kinds.Game(watcher)).wrap(value.game),
			install = own_install and call_observer.wrap_async_function(own_install, call_observer.no_value, watcher.began, function(result)
				local call = { does = "game.Entry.install", on = on(), result = result } --: is(call, Entry_install)
				return call
			end) or nil,
			uninstall = own_uninstall and call_observer.wrap_async_function(own_uninstall, call_observer.no_value, watcher.began, function(result)
				local call = { does = "game.Entry.uninstall", on = on(), result = result } --: is(call, Entry_uninstall)
				return call
			end) or nil,
			saves = call_observer.optional(kind_folder_Folder(watcher)).wrap(value.saves),
			list_mods = own_list_mods and call_observer.wrap_async_function(own_list_mods, call_observer.list(kinds.Mod(watcher)), watcher.began, function(result)
				local call = { does = "game.Entry.list_mods", on = on(), result = result } --: is(call, Entry_list_mods)
				return call
			end) or nil,
			language = call_observer.optional(kinds.Language(watcher)).wrap(value.language),
			ways = call_observer.list(kinds.LaunchOption(watcher)).wrap(value.ways),
		} --: is(wrapped, game.Entry)
		kept[1] = wrapped
		Entry_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Entry(value)
	--: is(value, game.Entry)
	--: returns(String)
	return call_observer.fields("Entry", call_observer.field("key", call_observer.quoted(value.key)) .. call_observer.field("about", texts.GameMetadata(value.about)) .. call_observer.field("game", call_observer.optional_text(texts.Game)(value.game)) .. call_observer.field("saves", call_observer.optional_text(folder_observer.texts.Folder)(value.saves)) .. call_observer.field("language", call_observer.optional_text(texts.Language)(value.language)) .. call_observer.field("ways", call_observer.list_text(texts.LaunchOption)(value.ways)))
end
function walks.Entry(value, visitor)
	--: is(value, game.Entry)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Entry
	if take then take(value) end
	walks.GameMetadata(value.about, visitor)
	call_observer.walk_optional(walks.Game)(value.game, visitor)
	call_observer.walk_optional(walk_folder_Folder)(value.saves, visitor)
	call_observer.walk_optional(walks.Language)(value.language, visitor)
	call_observer.walk_list(walks.LaunchOption)(value.ways, visitor)
end

function kinds.Library(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(game.Library, game.Library))
	local function unwrap(value)
		--: is(value, game.Library)
		--: returns(game.Library)
		return Library_originals[value] or value
	end
	local function wrap(value)
		--: is(value, game.Library)
		--: returns(game.Library)
		local own_list_games = value.list_games
		local own_find_one = value.find_one
		local kept = {} --: is(kept, List(game.Library))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			list_games = call_observer.wrap_async_function(own_list_games, call_observer.with_losses(call_observer.list(kinds.Entry(watcher))), watcher.began, function(result)
				local call = { does = "game.Library.list_games", on = on(), result = result } --: is(call, Library_list_games)
				return call
			end),
			find_one = function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text.unwrap(given), own_told) end, call_observer.optional(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "game.Library.find_one", on = on(), given = given_noted, result = result } --: is(call, Library_find_one)
				return call
			end)(told)
		end,
		} --: is(wrapped, game.Library)
		kept[1] = wrapped
		Library_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Library(value)
	--: is(value, game.Library)
	--: returns(String)
	return call_observer.fields("Library", call_observer.field("name", call_observer.quoted(value.name)))
end
function walks.Library(value, visitor)
	--: is(value, game.Library)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Library
	if take then take(value) end
end

function M.Play(value, watcher)
	--: is(value, game.Play)
	--: is(watcher, Watcher)
	--: returns(game.Play)
	return kinds.Play(watcher).wrap(value)
end

function M.Game(value, watcher)
	--: is(value, game.Game)
	--: is(watcher, Watcher)
	--: returns(game.Game)
	return kinds.Game(watcher).wrap(value)
end

function M.GameMetadata(value, watcher)
	--: is(value, game.GameMetadata)
	--: is(watcher, Watcher)
	--: returns(game.GameMetadata)
	return kinds.GameMetadata(watcher).wrap(value)
end

function M.Mod(value, watcher)
	--: is(value, game.Mod)
	--: is(watcher, Watcher)
	--: returns(game.Mod)
	return kinds.Mod(watcher).wrap(value)
end

function M.Language(value, watcher)
	--: is(value, game.Language)
	--: is(watcher, Watcher)
	--: returns(game.Language)
	return kinds.Language(watcher).wrap(value)
end

function M.LaunchOption(value, watcher)
	--: is(value, game.LaunchOption)
	--: is(watcher, Watcher)
	--: returns(game.LaunchOption)
	return kinds.LaunchOption(watcher).wrap(value)
end

function M.Entry(value, watcher)
	--: is(value, game.Entry)
	--: is(watcher, Watcher)
	--: returns(game.Entry)
	return kinds.Entry(watcher).wrap(value)
end

function M.Library(value, watcher)
	--: is(value, game.Library)
	--: is(watcher, Watcher)
	--: returns(game.Library)
	return kinds.Library(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.cancel" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.write" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.finish" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.cancel" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.make_separate" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.list" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.find_one" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_same_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_folder" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.follow_changes" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.list" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.find_one" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_same_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_folder" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.follow_changes" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Link.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.OtherEntry.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "people.Person.read_picture" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.Person.change" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.Person.remove" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.list_people" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.find_one" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.add_person" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.follow_changes" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBookAccount.add_address_book" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "game.Play.wait_for_end" then
		walks.Play(call.on, visitor)
	elseif call.does == "game.Play.quit" then
		walks.Play(call.on, visitor)
	elseif call.does == "game.Game.launch" then
		walks.Game(call.on, visitor)
		call_observer.walk_result(walks.Play)(call.result, visitor)
	elseif call.does == "game.Game.list_plays" then
		walks.Game(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Play))(call.result, visitor)
	elseif call.does == "game.GameMetadata.read_cover" then
		walks.GameMetadata(call.on, visitor)
	elseif call.does == "game.Mod.turn_on" then
		walks.Mod(call.on, visitor)
		call_observer.walk_result(walks.Mod)(call.result, visitor)
	elseif call.does == "game.Mod.turn_off" then
		walks.Mod(call.on, visitor)
		call_observer.walk_result(walks.Mod)(call.result, visitor)
	elseif call.does == "game.Language.choose" then
		walks.Language(call.on, visitor)
	elseif call.does == "game.LaunchOption.choose" then
		walks.LaunchOption(call.on, visitor)
	elseif call.does == "game.Entry.install" then
		walks.Entry(call.on, visitor)
	elseif call.does == "game.Entry.uninstall" then
		walks.Entry(call.on, visitor)
	elseif call.does == "game.Entry.list_mods" then
		walks.Entry(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Mod))(call.result, visitor)
	elseif call.does == "game.Library.list_games" then
		walks.Library(call.on, visitor)
		call_observer.walk_result(call_observer.walk_losses(call_observer.walk_list(walks.Entry)))(call.result, visitor)
	else
		walks.Library(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Entry))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_observer.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_observer.to_text(call)
	elseif call.does == "file.Writing.cancel" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_observer.to_text(call)
	elseif call.does == "folder.NewFileWriting.write" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.NewFileWriting.finish" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.NewFileWriting.cancel" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.PlacedFile.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.PlacedFile.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.PlacedFile.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.PlacedFile.make_separate" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.list" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.find_one" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_same_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_folder" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.follow_changes" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.list" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.find_one" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_same_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_folder" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.follow_changes" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Link.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.OtherEntry.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "people.Person.read_picture" then
		return people_observer.to_text(call)
	elseif call.does == "people.Person.change" then
		return people_observer.to_text(call)
	elseif call.does == "people.Person.remove" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.list_people" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.find_one" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.add_person" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.follow_changes" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBookAccount.add_address_book" then
		return people_observer.to_text(call)
	elseif call.does == "game.Play.wait_for_end" then
		return texts.Play(call.on) .. ": wait_for_end()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "game.Play.quit" then
		return texts.Play(call.on) .. ": quit()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "game.Game.launch" then
		return texts.Game(call.on) .. ": launch()" .. call_observer.result_text(texts.Play)(call.result)
	elseif call.does == "game.Game.list_plays" then
		return texts.Game(call.on) .. ": list_plays()" .. call_observer.result_text(call_observer.list_text(texts.Play))(call.result)
	elseif call.does == "game.GameMetadata.read_cover" then
		return texts.GameMetadata(call.on) .. ": read_cover()" .. call_observer.result_text(people_observer.texts.Picture)(call.result)
	elseif call.does == "game.Mod.turn_on" then
		return texts.Mod(call.on) .. ": turn_on()" .. call_observer.result_text(texts.Mod)(call.result)
	elseif call.does == "game.Mod.turn_off" then
		return texts.Mod(call.on) .. ": turn_off()" .. call_observer.result_text(texts.Mod)(call.result)
	elseif call.does == "game.Language.choose" then
		return texts.Language(call.on) .. ": choose(" .. call_observer.optional_text(call_observer.quoted)(call.given) .. ")" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "game.LaunchOption.choose" then
		return texts.LaunchOption(call.on) .. ": choose()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "game.Entry.install" then
		return texts.Entry(call.on) .. ": install()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "game.Entry.uninstall" then
		return texts.Entry(call.on) .. ": uninstall()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "game.Entry.list_mods" then
		return texts.Entry(call.on) .. ": list_mods()" .. call_observer.result_text(call_observer.list_text(texts.Mod))(call.result)
	elseif call.does == "game.Library.list_games" then
		return texts.Library(call.on) .. ": list_games()" .. call_observer.result_text(call_observer.losses_text(call_observer.list_text(texts.Entry)))(call.result)
	else
		return texts.Library(call.on) .. ": find_one(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(call_observer.optional_text(texts.Entry))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
