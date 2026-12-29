-- From lua/games/game.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local game = require("games.game")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local file = require("files.file")
local file_watched = require("files.file_watched")
local folder = require("folders.folder")
local folder_watched = require("folders.folder_watched")
local people = require("people.people")
local people_watched = require("people.people_watched")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "NewFile.content", "NewFileWriting.write", "NewPerson.notes", "Person.notes", "PersonChanges.notes", "Picture.content", "Text.text", "TextHas.text", "TextIs.text", "UnreadText.read", "Writing.write")
--: Play_wait_for_end = { does = "game.Play.wait_for_end", on = game.Play, result = Optional(results.Result(results.Nothing)) }
--: Play_quit = { does = "game.Play.quit", on = game.Play, result = Optional(results.Result(results.Nothing)) }
--: Game_launch = { does = "game.Game.launch", on = game.Game, result = Optional(results.Result(game.Play)) }
--: Game_list_plays = { does = "game.Game.list_plays", on = game.Game, result = Optional(results.Result(List(game.Play))) }
--: About_read_cover = { does = "game.About.read_cover", on = game.About, result = Optional(results.Result(people_watched.Picture)) }
--: Mod_turn_on = { does = "game.Mod.turn_on", on = game.Mod, result = Optional(results.Result(game.Mod)) }
--: Mod_turn_off = { does = "game.Mod.turn_off", on = game.Mod, result = Optional(results.Result(game.Mod)) }
--: Language_choose = { does = "game.Language.choose", on = game.Language, given = Optional(String), result = Optional(results.Result(results.Nothing)) }
--: Way_choose = { does = "game.Way.choose", on = game.Way, result = Optional(results.Result(results.Nothing)) }
--: Entry_install = { does = "game.Entry.install", on = game.Entry, result = Optional(results.Result(results.Nothing)) }
--: Entry_uninstall = { does = "game.Entry.uninstall", on = game.Entry, result = Optional(results.Result(results.Nothing)) }
--: Entry_list_mods = { does = "game.Entry.list_mods", on = game.Entry, result = Optional(results.Result(List(game.Mod))) }
--: Library_list_games = { does = "game.Library.list_games", on = game.Library, result = Optional(results.Result(watching.SeenWithLosses(List(game.Entry)))) }
--: Library_find_one = { does = "game.Library.find_one", on = game.Library, given = String, result = Optional(results.Result(Optional(game.Entry))) }
--: Call = OneOf(Play_wait_for_end, Play_quit, Game_launch, Game_list_plays, About_read_cover, Mod_turn_on, Mod_turn_off, Language_choose, Way_choose, Entry_install, Entry_uninstall, Entry_list_mods, Library_list_games, Library_find_one, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_give_up, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, folder_watched.NewFileWriting_write, folder_watched.NewFileWriting_finish, folder_watched.NewFileWriting_give_up, folder_watched.PlacedFile_remove, folder_watched.PlacedFile_rename, folder_watched.PlacedFile_move_to, folder_watched.PlacedFile_make_separate, folder_watched.Folder_list, folder_watched.Folder_find_one, folder_watched.Folder_add_file, folder_watched.Folder_add_file_in_pieces, folder_watched.Folder_add_same_file, folder_watched.Folder_add_folder, folder_watched.Folder_add_link, folder_watched.Folder_follow_changes, folder_watched.Subfolder_remove_if_empty, folder_watched.Subfolder_rename, folder_watched.Subfolder_move_to, folder_watched.Subfolder_list, folder_watched.Subfolder_find_one, folder_watched.Subfolder_add_file, folder_watched.Subfolder_add_file_in_pieces, folder_watched.Subfolder_add_same_file, folder_watched.Subfolder_add_folder, folder_watched.Subfolder_add_link, folder_watched.Subfolder_follow_changes, folder_watched.Link_remove, folder_watched.Other_remove, folder_watched.InAnother_remove_if_empty, folder_watched.InAnother_rename, folder_watched.InAnother_move_to, people_watched.Person_read_picture, people_watched.Person_change, people_watched.Person_remove, people_watched.AddressBook_list_people, people_watched.AddressBook_find_one, people_watched.AddressBook_add_person, people_watched.AddressBook_follow_changes, people_watched.AddressBook_remove_with_all_people, people_watched.AddressBookAccount_list_address_books, people_watched.AddressBookAccount_add_address_book)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Play = Optional(Function({ game.Play }, {})), Game = Optional(Function({ game.Game }, {})), About = Optional(Function({ game.About }, {})), Mod = Optional(Function({ game.Mod }, {})), Language = Optional(Function({ game.Language }, {})), Way = Optional(Function({ game.Way }, {})), Entry = Optional(Function({ game.Entry }, {})), Library = Optional(Function({ game.Library }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), NewFileWriting = Optional(Function({ folder.NewFileWriting }, {})), PlacedFile = Optional(Function({ folder.PlacedFile }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), Other = Optional(Function({ folder.Other }, {})), InAnother = Optional(Function({ folder.InAnother }, {})), Person = Optional(Function({ people_watched.Person }, {})), AddressBook = Optional(Function({ people.AddressBook }, {})), AddressBookAccount = Optional(Function({ people.AddressBookAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Play_originals = weak_map() --: is(Play_originals, Map(game.Play, game.Play))
local Game_originals = weak_map() --: is(Game_originals, Map(game.Game, game.Game))
local About_originals = weak_map() --: is(About_originals, Map(game.About, game.About))
local Mod_originals = weak_map() --: is(Mod_originals, Map(game.Mod, game.Mod))
local Language_originals = weak_map() --: is(Language_originals, Map(game.Language, game.Language))
local Way_originals = weak_map() --: is(Way_originals, Map(game.Way, game.Way))
local Entry_originals = weak_map() --: is(Entry_originals, Map(game.Entry, game.Entry))
local Library_originals = weak_map() --: is(Library_originals, Map(game.Library, game.Library))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(property_watcher, { Watcher }, { property_watched.Watcher })
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText }
end
--: is_function(property_visitor, { Visitor }, { property_watched.Visitor })

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(file_watcher, { Watcher }, { file_watched.Watcher })
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end
--: is_function(file_visitor, { Visitor }, { file_watched.Visitor })

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(folder_watcher, { Watcher }, { folder_watched.Watcher })
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, NewFileWriting = visitor.NewFileWriting, PlacedFile = visitor.PlacedFile, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, Other = visitor.Other, InAnother = visitor.InAnother }
end
--: is_function(folder_visitor, { Visitor }, { folder_watched.Visitor })
local function walk_folder_Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	folder_watched.walks.Folder(value, folder_visitor(visitor))
end
local function kind_folder_Folder(watcher)
	--: is(watcher, Watcher)
	return folder_watched.kinds.Folder(folder_watcher(watcher))
end

local function people_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(people_watcher, { Watcher }, { people_watched.Watcher })
local function people_visitor(visitor)
	--: is(visitor, Visitor)
	return { Person = visitor.Person, AddressBook = visitor.AddressBook, AddressBookAccount = visitor.AddressBookAccount }
end
--: is_function(people_visitor, { Visitor }, { people_watched.Visitor })
local function kind_people_Picture(watcher)
	--: is(watcher, Watcher)
	return people_watched.kinds.Picture(people_watcher(watcher))
end

function kinds.Play(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, game.Play)
		return Play_originals[value] or value
	end
	--: is_function(unwrap, { game.Play }, { game.Play })
	local function wrap(value)
		--: is(value, game.Play)
		local own_wait_for_end = value.wait_for_end
		local own_quit = value.quit
		local kept = {} --: is(kept, List(game.Play))
		local function on() return kept[1] or value end
		local wrapped = {
			wait_for_end = own_wait_for_end and watching.called(own_wait_for_end, watching.nothing, watcher.began, function(result)
				local call = { does = "game.Play.wait_for_end", on = on(), result = result } --: is(call, Play_wait_for_end)
				return call
			end) or nil,
			quit = own_quit and watching.called(own_quit, watching.nothing, watcher.began, function(result)
				local call = { does = "game.Play.quit", on = on(), result = result } --: is(call, Play_quit)
				return call
			end) or nil,
		} --: is(wrapped, game.Play)
		kept[1] = wrapped
		Play_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { game.Play }, { game.Play })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Play, { Watcher }, { watching.Kind(game.Play, game.Play) })
function texts.Play(_)
	--: is(_, game.Play)
	return "Play"
end
function walks.Play(value, visitor)
	--: is(value, game.Play)
	--: is(visitor, Visitor)
	local take = visitor.Play
	if take then take(value) end
end

function kinds.Game(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, game.Game)
		return Game_originals[value] or value
	end
	--: is_function(unwrap, { game.Game }, { game.Game })
	local function wrap(value)
		--: is(value, game.Game)
		local own_launch = value.launch
		local own_list_plays = value.list_plays
		local kept = {} --: is(kept, List(game.Game))
		local function on() return kept[1] or value end
		local wrapped = {
			launch = watching.called(own_launch, kinds.Play(watcher), watcher.began, function(result)
				local call = { does = "game.Game.launch", on = on(), result = result } --: is(call, Game_launch)
				return call
			end),
			list_plays = own_list_plays and watching.called(own_list_plays, watching.list(kinds.Play(watcher)), watcher.began, function(result)
				local call = { does = "game.Game.list_plays", on = on(), result = result } --: is(call, Game_list_plays)
				return call
			end) or nil,
		} --: is(wrapped, game.Game)
		kept[1] = wrapped
		Game_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { game.Game }, { game.Game })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Game, { Watcher }, { watching.Kind(game.Game, game.Game) })
function texts.Game(_)
	--: is(_, game.Game)
	return "Game"
end
function walks.Game(value, visitor)
	--: is(value, game.Game)
	--: is(visitor, Visitor)
	local take = visitor.Game
	if take then take(value) end
end

function kinds.About(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, game.About)
		return About_originals[value] or value
	end
	--: is_function(unwrap, { game.About }, { game.About })
	local function wrap(value)
		--: is(value, game.About)
		local own_read_cover = value.read_cover
		local kept = {} --: is(kept, List(game.About))
		local function on() return kept[1] or value end
		local wrapped = {
			title = value.title,
			description = value.description,
			tags = value.tags,
			played_seconds = value.played_seconds,
			last_played_unix_seconds = value.last_played_unix_seconds,
			size_bytes = value.size_bytes,
			read_cover = own_read_cover and watching.called(own_read_cover, kind_people_Picture(watcher), watcher.began, function(result)
				local call = { does = "game.About.read_cover", on = on(), result = result } --: is(call, About_read_cover)
				return call
			end) or nil,
		} --: is(wrapped, game.About)
		kept[1] = wrapped
		About_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { game.About }, { game.About })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.About, { Watcher }, { watching.Kind(game.About, game.About) })
function texts.About(value)
	--: is(value, game.About)
	return watching.fields("About", watching.field("title", watching.quoted(value.title)) .. watching.field("description", watching.quoted(value.description)) .. watching.field("tags", watching.list_text(watching.quoted)(value.tags)) .. watching.field("played_seconds", watching.optional_text(watching.number_text)(value.played_seconds)) .. watching.field("last_played_unix_seconds", watching.optional_text(watching.number_text)(value.last_played_unix_seconds)) .. watching.field("size_bytes", watching.optional_text(watching.number_text)(value.size_bytes)))
end
function walks.About(value, visitor)
	--: is(value, game.About)
	--: is(visitor, Visitor)
	local take = visitor.About
	if take then take(value) end
end

function kinds.Mod(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, game.Mod)
		return Mod_originals[value] or value
	end
	--: is_function(unwrap, { game.Mod }, { game.Mod })
	local function wrap(value)
		--: is(value, game.Mod)
		local own_turn_on = value.turn_on
		local own_turn_off = value.turn_off
		local kept = {} --: is(kept, List(game.Mod))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			description = value.description,
			is_on = value.is_on,
			turn_on = watching.called(own_turn_on, kinds.Mod(watcher), watcher.began, function(result)
				local call = { does = "game.Mod.turn_on", on = on(), result = result } --: is(call, Mod_turn_on)
				return call
			end),
			turn_off = watching.called(own_turn_off, kinds.Mod(watcher), watcher.began, function(result)
				local call = { does = "game.Mod.turn_off", on = on(), result = result } --: is(call, Mod_turn_off)
				return call
			end),
		} --: is(wrapped, game.Mod)
		kept[1] = wrapped
		Mod_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { game.Mod }, { game.Mod })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Mod, { Watcher }, { watching.Kind(game.Mod, game.Mod) })
function texts.Mod(value)
	--: is(value, game.Mod)
	return watching.fields("Mod", watching.field("name", watching.quoted(value.name)) .. watching.field("description", watching.quoted(value.description)) .. watching.field("is_on", watching.boolean_text(value.is_on)))
end
function walks.Mod(value, visitor)
	--: is(value, game.Mod)
	--: is(visitor, Visitor)
	local take = visitor.Mod
	if take then take(value) end
end

function kinds.Language(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, game.Language)
		return Language_originals[value] or value
	end
	--: is_function(unwrap, { game.Language }, { game.Language })
	local function wrap(value)
		--: is(value, game.Language)
		local own_choose = value.choose
		local kept = {} --: is(kept, List(game.Language))
		local function on() return kept[1] or value end
		local wrapped = {
			tag = value.tag,
			choose = own_choose and function(given, told)
			local given_noted = watching.optional(watching.text).note(given)
			return watching.called(function(own_told) return own_choose(watching.optional(watching.text).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "game.Language.choose", on = on(), given = given_noted, result = result } --: is(call, Language_choose)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, game.Language)
		kept[1] = wrapped
		Language_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { game.Language }, { game.Language })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Language, { Watcher }, { watching.Kind(game.Language, game.Language) })
function texts.Language(value)
	--: is(value, game.Language)
	return watching.fields("Language", watching.field("tag", watching.optional_text(watching.quoted)(value.tag)))
end
function walks.Language(value, visitor)
	--: is(value, game.Language)
	--: is(visitor, Visitor)
	local take = visitor.Language
	if take then take(value) end
end

function kinds.Way(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, game.Way)
		return Way_originals[value] or value
	end
	--: is_function(unwrap, { game.Way }, { game.Way })
	local function wrap(value)
		--: is(value, game.Way)
		local own_choose = value.choose
		local kept = {} --: is(kept, List(game.Way))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_chosen = value.is_chosen,
			choose = watching.called(own_choose, watching.nothing, watcher.began, function(result)
				local call = { does = "game.Way.choose", on = on(), result = result } --: is(call, Way_choose)
				return call
			end),
		} --: is(wrapped, game.Way)
		kept[1] = wrapped
		Way_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { game.Way }, { game.Way })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Way, { Watcher }, { watching.Kind(game.Way, game.Way) })
function texts.Way(value)
	--: is(value, game.Way)
	return watching.fields("Way", watching.field("name", watching.quoted(value.name)) .. watching.field("is_chosen", watching.boolean_text(value.is_chosen)))
end
function walks.Way(value, visitor)
	--: is(value, game.Way)
	--: is(visitor, Visitor)
	local take = visitor.Way
	if take then take(value) end
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, game.Entry)
		return Entry_originals[value] or value
	end
	--: is_function(unwrap, { game.Entry }, { game.Entry })
	local function wrap(value)
		--: is(value, game.Entry)
		local own_install = value.install
		local own_uninstall = value.uninstall
		local own_list_mods = value.list_mods
		local kept = {} --: is(kept, List(game.Entry))
		local function on() return kept[1] or value end
		local wrapped = {
			key = value.key,
			about = kinds.About(watcher).wrap(value.about),
			game = watching.optional(kinds.Game(watcher)).wrap(value.game),
			install = own_install and watching.called(own_install, watching.nothing, watcher.began, function(result)
				local call = { does = "game.Entry.install", on = on(), result = result } --: is(call, Entry_install)
				return call
			end) or nil,
			uninstall = own_uninstall and watching.called(own_uninstall, watching.nothing, watcher.began, function(result)
				local call = { does = "game.Entry.uninstall", on = on(), result = result } --: is(call, Entry_uninstall)
				return call
			end) or nil,
			saves = watching.optional(kind_folder_Folder(watcher)).wrap(value.saves),
			list_mods = own_list_mods and watching.called(own_list_mods, watching.list(kinds.Mod(watcher)), watcher.began, function(result)
				local call = { does = "game.Entry.list_mods", on = on(), result = result } --: is(call, Entry_list_mods)
				return call
			end) or nil,
			language = watching.optional(kinds.Language(watcher)).wrap(value.language),
			ways = watching.list(kinds.Way(watcher)).wrap(value.ways),
		} --: is(wrapped, game.Entry)
		kept[1] = wrapped
		Entry_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { game.Entry }, { game.Entry })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Entry, { Watcher }, { watching.Kind(game.Entry, game.Entry) })
function texts.Entry(value)
	--: is(value, game.Entry)
	return watching.fields("Entry", watching.field("key", watching.quoted(value.key)) .. watching.field("about", texts.About(value.about)) .. watching.field("game", watching.optional_text(texts.Game)(value.game)) .. watching.field("saves", watching.optional_text(folder_watched.texts.Folder)(value.saves)) .. watching.field("language", watching.optional_text(texts.Language)(value.language)) .. watching.field("ways", watching.list_text(texts.Way)(value.ways)))
end
function walks.Entry(value, visitor)
	--: is(value, game.Entry)
	--: is(visitor, Visitor)
	local take = visitor.Entry
	if take then take(value) end
	walks.About(value.about, visitor)
	watching.walk_optional(walks.Game)(value.game, visitor)
	watching.walk_optional(walk_folder_Folder)(value.saves, visitor)
	watching.walk_optional(walks.Language)(value.language, visitor)
	watching.walk_list(walks.Way)(value.ways, visitor)
end

function kinds.Library(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, game.Library)
		return Library_originals[value] or value
	end
	--: is_function(unwrap, { game.Library }, { game.Library })
	local function wrap(value)
		--: is(value, game.Library)
		local own_list_games = value.list_games
		local own_find_one = value.find_one
		local kept = {} --: is(kept, List(game.Library))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			list_games = watching.called(own_list_games, watching.with_losses(watching.list(kinds.Entry(watcher))), watcher.began, function(result)
				local call = { does = "game.Library.list_games", on = on(), result = result } --: is(call, Library_list_games)
				return call
			end),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "game.Library.find_one", on = on(), given = given_noted, result = result } --: is(call, Library_find_one)
				return call
			end)(told)
		end,
		} --: is(wrapped, game.Library)
		kept[1] = wrapped
		Library_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { game.Library }, { game.Library })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Library, { Watcher }, { watching.Kind(game.Library, game.Library) })
function texts.Library(value)
	--: is(value, game.Library)
	return watching.fields("Library", watching.field("name", watching.quoted(value.name)))
end
function walks.Library(value, visitor)
	--: is(value, game.Library)
	--: is(visitor, Visitor)
	local take = visitor.Library
	if take then take(value) end
end

function M.Play(value, watcher)
	--: is(value, game.Play)
	--: is(watcher, Watcher)
	return kinds.Play(watcher).wrap(value)
end
--: is_function(M.Play, { game.Play, Watcher }, { game.Play })

function M.Game(value, watcher)
	--: is(value, game.Game)
	--: is(watcher, Watcher)
	return kinds.Game(watcher).wrap(value)
end
--: is_function(M.Game, { game.Game, Watcher }, { game.Game })

function M.About(value, watcher)
	--: is(value, game.About)
	--: is(watcher, Watcher)
	return kinds.About(watcher).wrap(value)
end
--: is_function(M.About, { game.About, Watcher }, { game.About })

function M.Mod(value, watcher)
	--: is(value, game.Mod)
	--: is(watcher, Watcher)
	return kinds.Mod(watcher).wrap(value)
end
--: is_function(M.Mod, { game.Mod, Watcher }, { game.Mod })

function M.Language(value, watcher)
	--: is(value, game.Language)
	--: is(watcher, Watcher)
	return kinds.Language(watcher).wrap(value)
end
--: is_function(M.Language, { game.Language, Watcher }, { game.Language })

function M.Way(value, watcher)
	--: is(value, game.Way)
	--: is(watcher, Watcher)
	return kinds.Way(watcher).wrap(value)
end
--: is_function(M.Way, { game.Way, Watcher }, { game.Way })

function M.Entry(value, watcher)
	--: is(value, game.Entry)
	--: is(watcher, Watcher)
	return kinds.Entry(watcher).wrap(value)
end
--: is_function(M.Entry, { game.Entry, Watcher }, { game.Entry })

function M.Library(value, watcher)
	--: is(value, game.Library)
	--: is(watcher, Watcher)
	return kinds.Library(watcher).wrap(value)
end
--: is_function(M.Library, { game.Library, Watcher }, { game.Library })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.give_up" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.write" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.finish" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.give_up" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.make_separate" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.list" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.find_one" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_same_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_folder" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_link" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.follow_changes" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.list" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.find_one" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_same_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_folder" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_link" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.follow_changes" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Link.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Other.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.InAnother.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.InAnother.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.InAnother.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "people.Person.read_picture" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.Person.change" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.Person.remove" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.list_people" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.find_one" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.add_person" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.follow_changes" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBookAccount.add_address_book" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "game.Play.wait_for_end" then
		walks.Play(call.on, visitor)
	elseif call.does == "game.Play.quit" then
		walks.Play(call.on, visitor)
	elseif call.does == "game.Game.launch" then
		walks.Game(call.on, visitor)
		watching.walk_result(walks.Play)(call.result, visitor)
	elseif call.does == "game.Game.list_plays" then
		walks.Game(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Play))(call.result, visitor)
	elseif call.does == "game.About.read_cover" then
		walks.About(call.on, visitor)
	elseif call.does == "game.Mod.turn_on" then
		walks.Mod(call.on, visitor)
		watching.walk_result(walks.Mod)(call.result, visitor)
	elseif call.does == "game.Mod.turn_off" then
		walks.Mod(call.on, visitor)
		watching.walk_result(walks.Mod)(call.result, visitor)
	elseif call.does == "game.Language.choose" then
		walks.Language(call.on, visitor)
	elseif call.does == "game.Way.choose" then
		walks.Way(call.on, visitor)
	elseif call.does == "game.Entry.install" then
		walks.Entry(call.on, visitor)
	elseif call.does == "game.Entry.uninstall" then
		walks.Entry(call.on, visitor)
	elseif call.does == "game.Entry.list_mods" then
		walks.Entry(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Mod))(call.result, visitor)
	elseif call.does == "game.Library.list_games" then
		walks.Library(call.on, visitor)
		watching.walk_result(watching.walk_losses(watching.walk_list(walks.Entry)))(call.result, visitor)
	else
		walks.Library(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Entry))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.give_up" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.write" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.finish" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.give_up" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.make_separate" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.list" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.find_one" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_same_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_folder" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_link" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.follow_changes" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.list" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.find_one" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_same_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_folder" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_link" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.follow_changes" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Link.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Other.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.InAnother.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.InAnother.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.InAnother.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "people.Person.read_picture" then
		return people_watched.to_text(call)
	elseif call.does == "people.Person.change" then
		return people_watched.to_text(call)
	elseif call.does == "people.Person.remove" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.list_people" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.find_one" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.add_person" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.follow_changes" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBookAccount.add_address_book" then
		return people_watched.to_text(call)
	elseif call.does == "game.Play.wait_for_end" then
		return texts.Play(call.on) .. ": wait_for_end()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "game.Play.quit" then
		return texts.Play(call.on) .. ": quit()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "game.Game.launch" then
		return texts.Game(call.on) .. ": launch()" .. watching.result_text(texts.Play)(call.result)
	elseif call.does == "game.Game.list_plays" then
		return texts.Game(call.on) .. ": list_plays()" .. watching.result_text(watching.list_text(texts.Play))(call.result)
	elseif call.does == "game.About.read_cover" then
		return texts.About(call.on) .. ": read_cover()" .. watching.result_text(people_watched.texts.Picture)(call.result)
	elseif call.does == "game.Mod.turn_on" then
		return texts.Mod(call.on) .. ": turn_on()" .. watching.result_text(texts.Mod)(call.result)
	elseif call.does == "game.Mod.turn_off" then
		return texts.Mod(call.on) .. ": turn_off()" .. watching.result_text(texts.Mod)(call.result)
	elseif call.does == "game.Language.choose" then
		return texts.Language(call.on) .. ": choose(" .. watching.optional_text(watching.quoted)(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "game.Way.choose" then
		return texts.Way(call.on) .. ": choose()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "game.Entry.install" then
		return texts.Entry(call.on) .. ": install()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "game.Entry.uninstall" then
		return texts.Entry(call.on) .. ": uninstall()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "game.Entry.list_mods" then
		return texts.Entry(call.on) .. ": list_mods()" .. watching.result_text(watching.list_text(texts.Mod))(call.result)
	elseif call.does == "game.Library.list_games" then
		return texts.Library(call.on) .. ": list_games()" .. watching.result_text(watching.losses_text(watching.list_text(texts.Entry)))(call.result)
	else
		return texts.Library(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Entry))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
