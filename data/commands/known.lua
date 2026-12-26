-- What no description of these programs says in a form that a program can read, looked up by hand. Everything else about a
-- command comes from its own pages and its --help (lua/commands). A program that isn't here can be called all the same.
--
--   help: how it's asked about one of its commands, if not as in `git log --help`
--   lists: how it's asked for all of its commands, if its first page has only some
return {
	brz = { help = "help", lists = "help commands" },
	fossil = { help = "help", lists = "help -a" },
	sl = { help = "help", lists = "help commands" },
	svn = { help = "help" },
}
