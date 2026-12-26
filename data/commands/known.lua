-- What no description of these programs says in a form that a program can read, looked up by hand. Everything else about a
-- command comes from its own pages and its --help (lua/commands). A program that isn't here can be called all the same.
--
--   help: how it's asked about one of its commands, if not as in `git log --help`
--   lists: how it's asked for all of its commands, if its first page has only some
--   also: commands that even that leaves out
--   says: what its help should say, by command ("" for the program itself), written as help is. It counts more than what it does say
--   writes: forms for programs that commands can write and don't list as such (commands.output's ways); command: "" for all
--   zero: what it writes a zero byte for in a format (commands.output's format)
--   busy: Lua patterns of what it says when it could work later, as somebody else is using the same thing
return {
	brz = { help = "help", lists = "help commands" },
	find = { zero = "\\0" },
	-- timeline.c, find_option("format","F",1): it takes a value
	fossil = { help = "help", lists = "help -a", says = { timeline = "Options:\n  -F, --format FORMAT  Entry format\n" } },
	-- git-log(1), "PRETTY FORMATS"; lockfile.c, unable_to_lock_message
	git = { zero = "%x00", busy = { "Unable to create '.-%.lock': File exists" } },
	-- `hg help templating` and `hg help -v`: -T json is for all commands with a template. lock.py, "waiting for lock"
	hg = { writes = { { command = "", form = "json", words = { "--template", "json" }, from = "--template" } }, busy = { "waiting for lock on", "timed out waiting for lock" } },
	-- `jj help -k templates`: json(value) exists for commits and the like
	jj = { writes = { { command = "log", form = "json", words = { "--no-graph", "--template", "json(self) ++ \"\\n\"" }, from = "--template" } } },
	sl = { help = "help", lists = "help commands", also = { "init" }, writes = { { command = "", form = "json", words = { "--template", "json" }, from = "--template" } } },
	-- svn_error_codes.h, SVN_ERR_WC_LOCKED
	svn = { help = "help", busy = { "E155004" } },
}
