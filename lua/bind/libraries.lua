-- The libraries whose headers and claims ship with this: entries for library.lua. `root` is the directory of data/.
local kept = require("bind.kept")

--: local Entry = kept.Entry

return function(root)
	--: is(root, String)
	local c = root .. "data/c/"
	local list = {
		libc = { name = "libc", version = "musl 1.2.6",
			headers = { "dirent.h", "errno.h", "fcntl.h", "limits.h", "poll.h", "signal.h", "stdio.h", "stdlib.h", "string.h", "sys/mman.h",
				"sys/socket.h", "sys/stat.h", "time.h", "unistd.h" },
			directories = { c .. "libc/ARCH/", c .. "libc/" }, defines = { _GNU_SOURCE = "1" },
			claims = { c .. "claims/libc/man-pages.claims", c .. "claims/libc/syzkaller.claims", c .. "claims/libc/llvm.claims",
				c .. "claims/libc/vala.claims", c .. "claims/libc/looked-up.claims" },
			root = root, kept = c .. "kept/libc.ARCH",
			-- Those in bin/. No function of musl says its version.
			builds = { x86_64 = { d1656128169ecc566bb0afcbbcbda02c5ac8cd74 = "musl 1.2.6" },
				aarch64 = { a2407ccede8e47850e8ee6af52d0f8cc2effa2e0 = "musl 1.2.6" } } },
		harfbuzz = { name = "harfbuzz", version = "harfbuzz 15.2.0", headers = { "hb.h", "hb-ot.h" },
			directories = { c .. "harfbuzz/", c .. "libc/ARCH/", c .. "libc/" }, defines = {},
			claims = { c .. "claims/harfbuzz/comments.claims", c .. "claims/harfbuzz/looked-up.claims" },
			root = root, kept = c .. "kept/harfbuzz.ARCH", builds = {} },
	}
	--: is(list, Map(String, Entry))
	return list
end
