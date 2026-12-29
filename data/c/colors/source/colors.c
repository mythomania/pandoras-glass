// See data/c/colors/colors.h. tools/native.sh makes libcolors.so of this, tree-sitter and what of zlib unpacks.
#ifndef _WIN32
#include <dlfcn.h>
#include <fcntl.h>
#include <linux/filter.h>
#include <linux/landlock.h>
#include <linux/seccomp.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/syscall.h>
#include <unistd.h>
#else
#include <windows.h>
#undef IN
#endif
#include <regex.h>
#include <stddef.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "tree_sitter/api.h"
#ifndef _WIN32
#include "zlib.h"
#endif

#pragma GCC visibility push(default)
#include "colors.h"
#pragma GCC visibility pop

#define MOST_LANGUAGES 256
// Parts in parts: a program in a page in a document.
#define MOST_DEPTH 4
#define MOST_LAYERS 4096
// A longer text isn't one that a pattern is about.
#define MOST_MATCHED 4096
#define MOST_CAPTURED 65536
#define MOST_TEXT ((size_t)1 << 31)
#define MOST_QUERY ((size_t)1 << 24)
// Of a packed library, and of all names that a text has for languages that aren't there.
#define MOST_UNPACKED ((uint32_t)1 << 28)
#define MOST_MISSING 1024
// MFD_CLOEXEC and MFD_EXEC, which this C library doesn't show without _GNU_SOURCE, or doesn't know yet.
#define OWN_CLOEXEC 1
#define OWN_EXEC 0x10

// The last two are about the types of the nodes around: any of them, or the nearest.
enum kind { EQUAL, MATCH, ANY_OF, IN, RIGHT_IN };

struct condition {
	enum kind kind;
	bool is_not;
	uint32_t capture;
	int other; // a capture, or -1
	const char **texts; // the query's
	uint32_t *lengths;
	uint32_t count;
	regex_t pattern;
};

struct pattern {
	struct condition *conditions;
	uint32_t count;
	bool is_unknown, includes_children, is_combined;
	const char *language; // of a part, the query's, or NULL
	uint32_t language_length;
};

struct query {
	TSQuery *query;
	struct pattern *patterns;
	bool *is_silent; // captures that only the query itself needs
	uint32_t content, name; // captures of a part, or UINT32_MAX
	bool first_wins, has_combined;
};

struct language {
	const TSLanguage *grammar;
	char *names;
	struct query colors, inner;
};

// A part of the text in a language of its own; the first one is all of it.
struct layer {
	int language, depth;
	uint32_t from, to;
	TSTree *tree;
	TSRange *ranges;
	uint32_t range_count;
	bool is_changed, is_wanted;
};

struct piece {
	uint32_t from, to, depth, descendants, order, name;
	const void *node;
};

struct colors {
	struct language *languages[MOST_LANGUAGES];
	int language_count;
	TSParser *parser;
	TSQueryCursor *cursor;
	// The text, with room in the middle, where the last edit was: all from `gap` on is `room` further back.
	char *text;
	uint32_t length, gap, room;
	// A place, and where its line is.
	uint32_t known;
	TSPoint known_point;
	struct layer *layers;
	uint32_t layer_count, layer_room;
	struct piece *pieces;
	uint32_t piece_count, piece_room;
	// Names between spaces, with one before the first.
	char missing[MOST_MISSING];
	uint32_t missing_length;
};

const char *colors_version(void) {
	return "colors-2";
}

// The text ---------------------------------------------------------------------------------------

static char byte_at(const colors *all, uint32_t at) {
	return all->text[at < all->gap ? at : at + all->room];
}

static void copy_out(const colors *all, uint32_t from, uint32_t to, char *into) {
	uint32_t first = from >= all->gap ? 0 : (to < all->gap ? to : all->gap) - from;
	memcpy(into, all->text + from, first);
	memcpy(into + first, all->text + from + first + all->room, to - from - first);
}

static const char *read_text(void *payload, uint32_t at, TSPoint point, uint32_t *length) {
	(void)point;
	const colors *all = payload;
	if (at >= all->length) {
		*length = 0;
		return "";
	}
	*length = at < all->gap ? all->gap - at : all->length - at;
	return all->text + (at < all->gap ? at : at + all->room);
}

// The column of a place, going back from it to the beginning of its line.
static uint32_t column_at(const colors *all, uint32_t at) {
	uint32_t from = at;
	while (from > 0 && byte_at(all, from - 1) != '\n') from--;
	return at - from;
}

static TSPoint point_at(colors *all, uint32_t at) {
	TSPoint point = all->known_point;
	uint32_t known = all->known;
	if (at < known / 2) known = 0, point = (TSPoint){ 0, 0 };
	if (at >= known) {
		for (uint32_t i = known; i < at; i++) {
			if (byte_at(all, i) == '\n') point.row++, point.column = 0;
			else point.column++;
		}
	} else {
		for (uint32_t i = known; i > at; i--) point.row -= byte_at(all, i - 1) == '\n';
		point.column = column_at(all, at);
	}
	all->known = at;
	all->known_point = point;
	return point;
}


static bool give_room(colors *all, uint32_t at, uint32_t wanted) {
	if (at < all->gap) memmove(all->text + at + all->room, all->text + at, all->gap - at);
	else memmove(all->text + all->gap, all->text + all->gap + all->room, at - all->gap);
	all->gap = at;
	if (all->room >= wanted) return true;
	uint64_t room = (uint64_t)wanted + all->length / 8 + 4096;
	if (all->length + room > MOST_TEXT) return false;
	char *text = realloc(all->text, all->length + room);
	if (!text) return false;
	memmove(text + at + room, text + at + all->room, all->length - at);
	all->text = text;
	all->room = room;
	return true;
}

static void forget_layers(colors *all, uint32_t from) {
	for (uint32_t i = from; i < all->layer_count; i++) {
		if (all->layers[i].tree) ts_tree_delete(all->layers[i].tree);
		free(all->layers[i].ranges);
	}
	if (all->layer_count > from) all->layer_count = from;
}

// Languages --------------------------------------------------------------------------------------

static void forget_query(struct query *query) {
	if (!query->query) return;
	for (uint32_t i = 0; i < ts_query_pattern_count(query->query); i++) {
		for (uint32_t j = 0; j < query->patterns[i].count; j++) {
			struct condition *one = &query->patterns[i].conditions[j];
			if (one->kind == MATCH) regfree(&one->pattern);
			free(one->texts), free(one->lengths);
		}
		free(query->patterns[i].conditions);
	}
	free(query->patterns), free(query->is_silent);
	ts_query_delete(query->query);
	query->query = NULL;
}

colors *colors_new(void) {
	colors *all = calloc(1, sizeof *all);
	if (!all) return NULL;
	all->parser = ts_parser_new();
	all->cursor = ts_query_cursor_new();
	return all;
}

// The wall, and libraries ------------------------------------------------------------------------

#ifdef _WIN32
// All of this process is shut in before a library of ours is loaded (tools/win/locked.c), but a grammar that nobody has looked at could still take over what comes after: so none is loaded here.
int colors_shut(const char *files) {
	(void)files;
	return -1;
}

// Windows loads none from memory, so lua/writing/unpacking.lua has unpacked it. path: as lua/windows/files.lua has it, "/C:/..."; the process's manifest says that such names are UTF-8.
static void *load(const char *path) {
	return LoadLibraryExA(path[0] == '/' && path[1] && path[2] == ':' ? path + 1 : path, NULL, LOAD_LIBRARY_SEARCH_SYSTEM32);
}
static void *found_in(void *library, const char *symbol) { return (void *)GetProcAddress(library, symbol); }

static void *memmem(const void *all, size_t length, const void *wanted, size_t count) {
	const char *from = all;
	for (size_t at = 0; count <= length && at <= length - count; at++)
		if (!memcmp(from + at, wanted, count)) return (void *)(from + at);
	return NULL;
}
#else

// What loading a library takes, and all that lua/locked/lock.lua and what it leaves need afterwards.
static const int ALLOWED[] = {
	SYS_read, SYS_write, SYS_readv, SYS_writev, SYS_pread64, SYS_pwrite64, SYS_pwritev2, SYS_lseek, SYS_fstat, SYS_newfstatat, SYS_statx,
	SYS_close, SYS_openat, SYS_readlinkat, SYS_fcntl, SYS_mmap, SYS_mprotect, SYS_munmap, SYS_mremap, SYS_madvise, SYS_brk, SYS_futex,
	SYS_sched_yield, SYS_sched_getaffinity, SYS_set_robust_list, SYS_gettid, SYS_clock_gettime, SYS_gettimeofday, SYS_clock_nanosleep,
	SYS_nanosleep, SYS_getrandom, SYS_rt_sigaction, SYS_rt_sigprocmask, SYS_rt_sigreturn, SYS_restart_syscall, SYS_exit, SYS_exit_group,
	SYS_memfd_create, SYS_ftruncate, SYS_prctl, SYS_setrlimit, SYS_prlimit64, SYS_landlock_create_ruleset, SYS_landlock_restrict_self,
#ifdef SYS_open
	SYS_open, SYS_readlink, SYS_stat,
#endif
};
#define ALLOWED_COUNT (sizeof ALLOWED / sizeof *ALLOWED)

#if defined(__x86_64__)
#define OWN_ARCHITECTURE 0xC000003E // AUDIT_ARCH_X86_64
#else
#define OWN_ARCHITECTURE 0xC00000B7 // AUDIT_ARCH_AARCH64
#endif

static bool shut_files(const char *files) {
	long version = syscall(SYS_landlock_create_ruleset, NULL, 0, LANDLOCK_CREATE_RULESET_VERSION);
	if (version < 1) return false;
	// Each version knows more rights, and refuses those that it doesn't have.
	struct landlock_ruleset_attr rights = { .handled_access_fs = (LANDLOCK_ACCESS_FS_MAKE_SYM << 1) - 1 };
	if (version >= 2) rights.handled_access_fs |= LANDLOCK_ACCESS_FS_REFER;
	if (version >= 3) rights.handled_access_fs |= LANDLOCK_ACCESS_FS_TRUNCATE;
	if (version >= 5) rights.handled_access_fs |= LANDLOCK_ACCESS_FS_IOCTL_DEV;
	int rules = syscall(SYS_landlock_create_ruleset, &rights, sizeof rights.handled_access_fs, 0);
	if (rules < 0) return false;
	bool done = true;
	for (const char *end; done && (end = strchr(files, '\n')); files = end + 1) {
		char *path = strndup(files, end - files);
		struct landlock_path_beneath_attr rule = { .allowed_access = LANDLOCK_ACCESS_FS_READ_FILE };
		rule.parent_fd = path ? open(path, O_PATH | O_CLOEXEC) : -1;
		free(path);
		// One that isn't there can't be loaded either.
		if (rule.parent_fd < 0) continue;
		done = syscall(SYS_landlock_add_rule, rules, LANDLOCK_RULE_PATH_BENEATH, &rule, 0) == 0;
		close(rule.parent_fd);
	}
	done = done && prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) == 0 && syscall(SYS_landlock_restrict_self, rules, 0) == 0;
	close(rules);
	return done;
}

int colors_shut(const char *files) {
	if (!shut_files(files)) return -1;
	struct sock_filter filter[ALLOWED_COUNT + 6];
	size_t count = 0;
	filter[count++] = (struct sock_filter)BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, arch));
	filter[count++] = (struct sock_filter)BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, OWN_ARCHITECTURE, 1, 0);
	filter[count++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL_PROCESS);
	filter[count++] = (struct sock_filter)BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr));
	for (size_t i = 0; i < ALLOWED_COUNT; i++)
		filter[count++] = (struct sock_filter)BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, ALLOWED[i], ALLOWED_COUNT - i, 0);
	filter[count++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | 1); // EPERM
	filter[count++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW);
	struct sock_fprog program = { .len = count, .filter = filter };
	return prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &program) == 0 ? 0 : -1;
}

// The library that is packed in a file, as gzip does it, in memory: a descriptor, or -1.
static int unpacked(int file) {
	unsigned char ends[4];
	off_t size = lseek(file, 0, SEEK_END);
	if (size < 18 || pread(file, ends, 4, size - 4) != 4) return -1;
	uint32_t length = ends[0] | ends[1] << 8 | ends[2] << 16 | (uint32_t)ends[3] << 24;
	if (length == 0 || length > MOST_UNPACKED) return -1;
	unsigned char *packed = mmap(NULL, size, PROT_READ, MAP_PRIVATE, file, 0);
	if (packed == MAP_FAILED) return -1;
	// Systems from Linux 6.3 on may refuse to run what is in memory unless one says that it's for that; older ones don't know the flag.
	int into = syscall(SYS_memfd_create, "language", OWN_CLOEXEC | OWN_EXEC);
	if (into < 0) into = syscall(SYS_memfd_create, "language", OWN_CLOEXEC);
	unsigned char *plain = into >= 0 && ftruncate(into, length) == 0 ? mmap(NULL, length, PROT_READ | PROT_WRITE, MAP_SHARED, into, 0) : MAP_FAILED;
	bool done = false;
	if (plain != MAP_FAILED) {
		z_stream stream = { .next_in = packed, .avail_in = size, .next_out = plain, .avail_out = length };
		if (inflateInit2(&stream, 15 + 16) == Z_OK) {
			done = inflate(&stream, Z_FINISH) == Z_STREAM_END && stream.total_out == length;
			inflateEnd(&stream);
		}
		munmap(plain, length);
	}
	munmap(packed, size);
	if (!done && into >= 0) close(into), into = -1;
	return into;
}

static void *load(const char *path) {
	int file = open(path, O_RDONLY | O_CLOEXEC);
	if (file < 0) return NULL;
	unsigned char begins[2] = { 0, 0 };
	bool is_packed = pread(file, begins, 2, 0) == 2 && begins[0] == 0x1f && begins[1] == 0x8b;
	int own = is_packed ? unpacked(file) : -1;
	close(file);
	if (!is_packed) return dlopen(path, RTLD_NOW | RTLD_LOCAL);
	if (own < 0) return NULL;
	char name[32];
	snprintf(name, sizeof name, "/proc/self/fd/%d", own);
	// It stays open: the next one would have the same number, and with it the same name, by which dlopen knows what it has already.
	return dlopen(name, RTLD_NOW | RTLD_LOCAL);
}
static void *found_in(void *library, const char *symbol) { return dlsym(library, symbol); }
#endif

int colors_language(colors *all, const char *path, const char *symbol, const char *names) {
	if (all->language_count == MOST_LANGUAGES) return -1;
	void *library = load(path);
	const TSLanguage *(*make)(void) = library ? (const TSLanguage *(*)(void))found_in(library, symbol) : NULL;
	const TSLanguage *grammar = make ? make() : NULL;
	if (!grammar || !ts_parser_set_language(all->parser, grammar)) return -1;
	struct language *language = calloc(1, sizeof *language);
	if (!language || !(language->names = strdup(names))) return -1;
	language->grammar = grammar;
	all->languages[all->language_count] = language;
	return all->language_count++;
}

static struct language *language_of(const colors *all, int number) {
	return number >= 0 && number < all->language_count ? all->languages[number] : NULL;
}

// Those that aren't there are kept for colors_missing.
static int language_called(colors *all, const char *name, uint32_t length) {
	char wanted[66];
	if (length == 0 || length > 64) return -1;
	wanted[0] = ' ';
	for (uint32_t i = 0; i < length; i++) wanted[i + 1] = name[i] >= 'A' && name[i] <= 'Z' ? name[i] + 32 : name[i];
	wanted[length + 1] = ' ';
	if (memchr(wanted + 1, ' ', length)) return -1;
	for (int i = 0; i < all->language_count; i++)
		if (memmem(all->languages[i]->names, strlen(all->languages[i]->names), wanted, length + 2)) return i;
	for (uint32_t i = 1; i <= length; i++) {
		char c = wanted[i];
		if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || strchr("_-+#.", c)) || !c) return -1;
	}
	if (all->missing_length == 0) all->missing[all->missing_length++] = ' ';
	if (all->missing_length + length + 1 <= MOST_MISSING && !memmem(all->missing, all->missing_length, wanted, length + 2)) {
		memcpy(all->missing + all->missing_length, wanted + 1, length + 1);
		all->missing_length += length + 1;
	}
	return -1;
}

int colors_missing(colors *all, unsigned char *room, size_t size) {
	uint32_t length = all->missing_length;
	if (length > size) return -1;
	memcpy(room, all->missing, length);
	all->missing_length = 0;
	return (int)length;
}

// The expressions of queries are those of Rust; regcomp knows \w, \d and \s, but not within [], and no (?:.
static bool compile(regex_t *pattern, const char *text, uint32_t length) {
	char *own = malloc((size_t)length * 10 + 1);
	if (!own) return false;
	size_t to = 0;
	bool within = false;
	for (uint32_t i = 0; i < length; i++) {
		char c = text[i], after = i + 1 < length ? text[i + 1] : 0;
		if (within && c == '\\') {
			const char *set = after == 'd' ? "0-9" : after == 'w' ? "a-zA-Z0-9_" : after == 's' ? " \t\r\n" : NULL;
			if (set) {
				strcpy(own + to, set);
				to += strlen(set);
			} else if (after) own[to++] = after;
			i++;
		} else if (!within && c == '\\' && after) {
			own[to++] = c, own[to++] = after, i++;
		} else if (!within && c == '(' && after == '?') {
			if (i + 2 >= length || text[i + 2] != ':') {
				free(own);
				return false;
			}
			own[to++] = c, i += 2;
		} else {
			if (c == '[' && !within) {
				within = true;
				own[to++] = c;
				if (after == '^') own[to++] = after, i++;
				continue;
			}
			if (c == ']') within = false;
			own[to++] = c;
		}
	}
	own[to] = 0;
	bool done = regcomp(pattern, own, REG_EXTENDED | REG_NOSUB) == 0;
	free(own);
	return done;
}

// Many queries were written for an editor whose expressions are Lua's patterns.
static bool compile_lua(regex_t *pattern, const char *text, uint32_t length) {
	char *own = malloc((size_t)length * 12 + 1);
	if (!own) return false;
	size_t to = 0;
	bool within = false;
	for (uint32_t i = 0; i < length; i++) {
		char c = text[i], after = i + 1 < length ? text[i + 1] : 0;
		if (c == '%' && after) {
			const char *set = after == 'u' ? "A-Z" : after == 'l' ? "a-z" : after == 'a' ? "a-zA-Z" : after == 'd' ? "0-9" : after == 'w' ? "a-zA-Z0-9" : after == 's' ? "\\s" : NULL;
			if (set) to += sprintf(own + to, within || after == 's' ? "%s" : "[%s]", set);
			else own[to++] = '\\', own[to++] = after;
			i++;
			continue;
		}
		if (c == '[' && !within) {
			within = true;
			own[to++] = c;
			if (after == '^') own[to++] = after, i++;
			continue;
		}
		if (c == ']') within = false;
		if (!within && c == '-') c = '*';
		if (c == '\\' || (!within && strchr("{}|", c))) own[to++] = '\\';
		own[to++] = c;
	}
	bool done = compile(pattern, own, to);
	free(own);
	return done;
}

static bool is_called(const char *text, uint32_t length, const char *wanted) {
	return length == strlen(wanted) && !memcmp(text, wanted, length);
}

// One predicate, from its name to before its end. False if it isn't known.
static bool add_condition(const TSQuery *query, struct pattern *pattern, const TSQueryPredicateStep *steps, uint32_t count) {
	uint32_t length;
	const char *name = ts_query_string_value_for_id(query, steps[0].value_id, &length);
	if (is_called(name, length, "set!")) {
		uint32_t at = 1;
		while (at < count && steps[at].type == TSQueryPredicateStepTypeCapture) at++;
		if (at >= count) return true;
		name = ts_query_string_value_for_id(query, steps[at].value_id, &length);
		if (is_called(name, length, "injection.include-children")) pattern->includes_children = true;
		else if (is_called(name, length, "injection.combined")) pattern->is_combined = true;
		else if (is_called(name, length, "injection.language") && at + 1 < count)
			pattern->language = ts_query_string_value_for_id(query, steps[at + 1].value_id, &pattern->language_length);
		return true;
	}
	// Only for who follows where names come from, which nobody does here. Without it, a name of one's own can look like a known one.
	if (is_called(name, length, "is?") || is_called(name, length, "is-not?")) return true;
	struct condition one = { .other = -1 };
	if (length > 4 && !memcmp(name, "not-", 4)) one.is_not = true, name += 4, length -= 4;
	bool is_lua = is_called(name, length, "lua-match?");
	if (is_called(name, length, "eq?")) one.kind = EQUAL;
	else if (is_lua || is_called(name, length, "match?")) one.kind = MATCH;
	else if (is_called(name, length, "has-ancestor?")) one.kind = IN;
	else if (is_called(name, length, "has-parent?")) one.kind = RIGHT_IN;
	else if (is_called(name, length, "any-of?")) one.kind = ANY_OF;
	else return false;
	if (count < 3 || steps[1].type != TSQueryPredicateStepTypeCapture) return false;
	one.capture = steps[1].value_id;
	if (steps[2].type == TSQueryPredicateStepTypeCapture) {
		if (one.kind != EQUAL) return false;
		one.other = steps[2].value_id;
	} else {
		one.count = count - 2;
		one.texts = calloc(one.count, sizeof *one.texts);
		one.lengths = calloc(one.count, sizeof *one.lengths);
		if (!one.texts || !one.lengths) return false;
		for (uint32_t i = 0; i < one.count; i++) {
			if (steps[i + 2].type != TSQueryPredicateStepTypeString) return false;
			one.texts[i] = ts_query_string_value_for_id(query, steps[i + 2].value_id, &one.lengths[i]);
		}
		if (one.kind == MATCH && !(is_lua ? compile_lua : compile)(&one.pattern, one.texts[0], one.lengths[0])) return false;
	}
	struct condition *more = realloc(pattern->conditions, (pattern->count + 1) * sizeof *more);
	if (!more) return false;
	pattern->conditions = more;
	more[pattern->count++] = one;
	return true;
}

int colors_query(colors *all, int number, int is_inner, int first_wins, const unsigned char *text, size_t length) {
	struct language *language = language_of(all, number);
	if (!language || length > MOST_QUERY) return -1;
	uint32_t wrong_at;
	TSQueryError error;
	TSQuery *query = ts_query_new(language->grammar, (const char *)text, length, &wrong_at, &error);
	if (!query) return -1 - (int)wrong_at;
	uint32_t count = ts_query_pattern_count(query), captures = ts_query_capture_count(query), step_count;
	struct query *own = is_inner ? &language->inner : &language->colors;
	forget_query(own);
	*own = (struct query){ .query = query, .content = UINT32_MAX, .name = UINT32_MAX, .first_wins = first_wins != 0 };
	own->patterns = calloc(count + 1, sizeof *own->patterns);
	own->is_silent = calloc(captures + 1, sizeof *own->is_silent);
	if (!own->patterns || !own->is_silent) abort();
	for (uint32_t i = 0; i < captures; i++) {
		uint32_t size;
		const char *name = ts_query_capture_name_for_id(query, i, &size);
		own->is_silent[i] = name[0] == '_' || (size > 6 && !memcmp(name, "local.", 6)) || (size > 10 && !memcmp(name, "injection.", 10))
			|| is_called(name, size, "spell") || is_called(name, size, "nospell") || is_called(name, size, "conceal");
		if (is_called(name, size, "injection.content")) own->content = i;
		if (is_called(name, size, "injection.language")) own->name = i;
	}
	int unknown = 0;
	for (uint32_t i = 0; i < count; i++) {
		const TSQueryPredicateStep *steps = ts_query_predicates_for_pattern(query, i, &step_count);
		for (uint32_t from = 0, to = 0; to < step_count; to++) {
			if (steps[to].type != TSQueryPredicateStepTypeDone) continue;
			if (to > from && !add_condition(query, &own->patterns[i], steps + from, to - from)) own->patterns[i].is_unknown = true;
			from = to + 1;
		}
		unknown += own->patterns[i].is_unknown;
		own->has_combined |= own->patterns[i].is_combined;
	}
	return unknown;
}

// Libraries of grammars can't be closed: others may have come to need them.
void colors_free(colors *all) {
	forget_layers(all, 0);
	for (int i = 0; i < all->language_count; i++) {
		forget_query(&all->languages[i]->colors);
		forget_query(&all->languages[i]->inner);
		free(all->languages[i]->names);
		free(all->languages[i]);
	}
	ts_parser_delete(all->parser);
	ts_query_cursor_delete(all->cursor);
	free(all->text), free(all->layers), free(all->pieces), free(all);
}

int colors_names(colors *all, int number, unsigned char *room, size_t size) {
	struct language *language = language_of(all, number);
	if (!language || !language->colors.query) return 0;
	size_t to = 0;
	uint32_t count = ts_query_capture_count(language->colors.query);
	for (uint32_t i = 0; i < count; i++) {
		uint32_t length;
		const char *name = ts_query_capture_name_for_id(language->colors.query, i, &length);
		if (to + length + 1 <= size) {
			memcpy(room + to, name, length);
			room[to + length] = 0;
		}
		to += length + 1;
	}
	return (int)to;
}

// Reading ----------------------------------------------------------------------------------------


static struct layer *add_layer(colors *all, struct layer one) {
	if (all->layer_count == all->layer_room) {
		uint32_t room = all->layer_room * 2 + 16;
		struct layer *more = realloc(all->layers, room * sizeof *more);
		if (!more) return NULL;
		all->layers = more, all->layer_room = room;
	}
	all->layers[all->layer_count] = one;
	return &all->layers[all->layer_count++];
}

static bool read_layer(colors *all, struct layer *layer) {
	if (layer->tree && !layer->is_changed) return true;
	struct language *language = language_of(all, layer->language);
	if (!ts_parser_set_language(all->parser, language->grammar)) return false;
	if (!ts_parser_set_included_ranges(all->parser, layer->ranges, layer->range_count)) return false;
	TSInput input = { .payload = all, .read = read_text, .encoding = TSInputEncodingUTF8 };
	TSTree *tree = ts_parser_parse(all->parser, layer->tree, input);
	if (!tree) return false;
	if (layer->tree) ts_tree_delete(layer->tree);
	layer->tree = tree;
	layer->is_changed = false;
	return true;
}

int colors_text(colors *all, int number, const unsigned char *text, size_t length) {
	if (!language_of(all, number) || length > MOST_TEXT) return -1;
	forget_layers(all, 0);
	free(all->text);
	all->length = all->gap = all->known = 0;
	all->known_point = (TSPoint){ 0, 0 };
	all->room = 0;
	all->text = malloc(length + 4096);
	if (!all->text) return -1;
	memcpy(all->text + 4096, text, length);
	all->length = length;
	all->room = 4096;
	return add_layer(all, (struct layer){ .language = number, .to = length, .is_changed = true }) ? 0 : -1;
}

int colors_edit(colors *all, uint32_t count, const unsigned char *edits, size_t length) {
	size_t at = (size_t)count * 12;
	if (at > length) return -1;
	for (uint32_t i = 0; i < count; i++) {
		uint32_t numbers[3];
		memcpy(numbers, edits + (size_t)i * 12, sizeof numbers);
		uint32_t place = numbers[0], removed = numbers[1], added = numbers[2];
		if (place > all->length || removed > all->length - place || added > length - at || !give_room(all, place, added)) return -1;
		TSInputEdit edit = { .start_byte = place, .old_end_byte = place + removed, .new_end_byte = place + added };
		edit.start_point = point_at(all, place);
		edit.old_end_point = point_at(all, place + removed);
		all->known = place, all->known_point = edit.start_point;
		memcpy(all->text + all->gap, edits + at, added);
		at += added;
		all->gap += added;
		all->room = all->room + removed - added;
		all->length = all->length - removed + added;
		edit.new_end_point = point_at(all, place + added);
		uint32_t kept = 0;
		for (uint32_t j = 0; j < all->layer_count; j++) {
			struct layer *layer = &all->layers[j];
			bool is_whole = j == 0;
			if (!is_whole && layer->from >= place && layer->to <= place + removed) {
				if (layer->tree) ts_tree_delete(layer->tree);
				free(layer->ranges);
				continue;
			}
			if (layer->tree) ts_tree_edit(layer->tree, &edit);
			for (uint32_t k = 0; k < layer->range_count; k++) ts_range_edit(&layer->ranges[k], &edit);
			if (is_whole || (layer->from <= place + removed && layer->to >= place)) layer->is_changed = true;
			if (layer->from > place) layer->from = layer->from >= place + removed ? layer->from - removed + added : place + added;
			if (is_whole) layer->to = all->length;
			else if (layer->to >= place + removed) layer->to = layer->to - removed + added;
			else if (layer->to > place) layer->to = place;
			all->layers[kept++] = *layer;
		}
		all->layer_count = kept;
	}
	return 0;
}

int colors_read(colors *all) {
	return all->layer_count > 0 && read_layer(all, &all->layers[0]) ? 0 : -1;
}

// Finding ----------------------------------------------------------------------------------------

static bool is_text(const colors *all, const struct condition *one, const char *text, uint32_t length) {
	if (one->kind == MATCH) return regexec(&one->pattern, text, 0, NULL, 0) == 0;
	for (uint32_t i = 0; i < one->count; i++)
		if (length == one->lengths[i] && !memcmp(text, one->texts[i], length)) return true;
	return false;
}

static bool copy_node(const colors *all, TSNode node, char *into, uint32_t *length) {
	uint32_t from = ts_node_start_byte(node), to = ts_node_end_byte(node);
	if (to < from || to > all->length || to - from > MOST_MATCHED) return false;
	copy_out(all, from, to, into);
	into[to - from] = 0;
	*length = to - from;
	return true;
}

static bool is_in(const struct condition *one, TSNode node) {
	do {
		node = ts_node_parent(node);
		if (ts_node_is_null(node)) return false;
		const char *type = ts_node_type(node);
		for (uint32_t i = 0; i < one->count; i++)
			if (is_called(type, strlen(type), one->texts[i])) return true;
	} while (one->kind == IN);
	return false;
}

static bool holds(const colors *all, const struct pattern *pattern, const TSQueryMatch *match) {
	char text[MOST_MATCHED + 1], other[MOST_MATCHED + 1];
	uint32_t length, other_length;
	if (pattern->is_unknown) return false;
	for (uint32_t i = 0; i < pattern->count; i++) {
		const struct condition *one = &pattern->conditions[i];
		for (uint32_t j = 0; j < match->capture_count; j++) {
			if (match->captures[j].index != one->capture) continue;
			bool is_so = false;
			if (one->kind == IN || one->kind == RIGHT_IN) is_so = is_in(one, match->captures[j].node);
			else if (copy_node(all, match->captures[j].node, text, &length)) {
				if (one->other < 0) is_so = is_text(all, one, text, length);
				for (uint32_t k = 0; one->other >= 0 && k < match->capture_count; k++) {
					if (match->captures[k].index != (uint32_t)one->other) continue;
					is_so = copy_node(all, match->captures[k].node, other, &other_length) && other_length == length && !memcmp(text, other, length);
				}
			}
			if (is_so == one->is_not) return false;
		}
	}
	return true;
}

static bool add_piece(colors *all, struct piece one) {
	if (all->piece_count == MOST_CAPTURED) return false;
	if (all->piece_count == all->piece_room) {
		uint32_t room = all->piece_room * 2 + 256;
		struct piece *more = realloc(all->pieces, room * sizeof *more);
		if (!more) return false;
		all->pieces = more, all->piece_room = room;
	}
	all->pieces[all->piece_count++] = one;
	return true;
}

static void find_pieces(colors *all, const struct layer *layer, uint32_t from, uint32_t to) {
	const struct query *query = &language_of(all, layer->language)->colors;
	if (!query->query) return;
	ts_query_cursor_set_byte_range(all->cursor, from, to);
	ts_query_cursor_exec(all->cursor, query->query, ts_tree_root_node(layer->tree));
	TSQueryMatch match;
	while (ts_query_cursor_next_match(all->cursor, &match)) {
		if (!holds(all, &query->patterns[match.pattern_index], &match)) continue;
		for (uint32_t i = 0; i < match.capture_count; i++) {
			TSQueryCapture capture = match.captures[i];
			uint32_t start = ts_node_start_byte(capture.node), end = ts_node_end_byte(capture.node);
			if (query->is_silent[capture.index] || start >= to || end <= from || start >= end) continue;
			struct piece one = { .from = start < from ? from : start, .to = end > to ? to : end, .depth = layer->depth,
				.descendants = ts_node_descendant_count(capture.node), .node = capture.node.id,
				.order = query->first_wins ? UINT32_MAX - match.pattern_index : match.pattern_index, .name = capture.index | (uint32_t)layer->language << 16 };
			if (!add_piece(all, one)) return;
		}
	}
}

// Whether the layer has these ranges already. If it hasn't, it gets them.
static bool set_ranges(struct layer *layer, TSRange *ranges, uint32_t count) {
	bool is_same = layer->range_count == count;
	for (uint32_t i = 0; is_same && i < count; i++)
		is_same = layer->ranges[i].start_byte == ranges[i].start_byte && layer->ranges[i].end_byte == ranges[i].end_byte;
	free(layer->ranges);
	layer->ranges = ranges, layer->range_count = count;
	if (!is_same) layer->is_changed = true;
	return is_same;
}

// The ranges of a node, without its named children unless they belong to it. Others are only how its own text is read: in Markdown each space is one.
static TSRange *ranges_of(TSNode node, bool includes_children, uint32_t *count) {
	uint32_t children = includes_children ? 0 : ts_node_named_child_count(node);
	TSRange *ranges = malloc((children + 1) * sizeof *ranges);
	if (!ranges) return NULL;
	TSRange rest = { ts_node_start_point(node), ts_node_end_point(node), ts_node_start_byte(node), ts_node_end_byte(node) };
	*count = 0;
	if (children > 0) {
		TSTreeCursor cursor = ts_tree_cursor_new(node);
		for (bool more = ts_tree_cursor_goto_first_child(&cursor); more; more = ts_tree_cursor_goto_next_sibling(&cursor)) {
			TSNode child = ts_tree_cursor_current_node(&cursor);
			if (!ts_node_is_named(child)) continue;
			uint32_t start = ts_node_start_byte(child);
			if (start > rest.start_byte && *count < children)
				ranges[(*count)++] = (TSRange){ rest.start_point, ts_node_start_point(child), rest.start_byte, start };
			rest.start_byte = ts_node_end_byte(child), rest.start_point = ts_node_end_point(child);
		}
		ts_tree_cursor_delete(&cursor);
	}
	if (rest.end_byte > rest.start_byte) ranges[(*count)++] = rest;
	return ranges;
}

static TSRange cut(TSRange one, const TSRange *by) {
	if (by->start_byte > one.start_byte) one.start_byte = by->start_byte, one.start_point = by->start_point;
	if (by->end_byte < one.end_byte) one.end_byte = by->end_byte, one.end_point = by->end_point;
	return one;
}

// What of these ranges is in the layer: its nodes also reach over the text that it leaves out. Frees them.
static TSRange *ranges_in(const struct layer *layer, TSRange *ranges, uint32_t *count) {
	if (layer->range_count < 2 || *count == 0) return ranges;
	uint32_t low = 0, high = layer->range_count, found = 0, room = *count + 8;
	while (low < high) {
		uint32_t middle = (low + high) / 2;
		if (layer->ranges[middle].end_byte <= ranges[0].start_byte) low = middle + 1;
		else high = middle;
	}
	TSRange *own = malloc(room * sizeof *own);
	for (uint32_t i = 0; own && i < *count && low < layer->range_count;) {
		TSRange one = cut(ranges[i], &layer->ranges[low]);
		if (one.start_byte < one.end_byte) {
			if (found == room) {
				TSRange *more = realloc(own, (room *= 2) * sizeof *own);
				if (!more) {
					free(own);
					own = NULL;
					break;
				}
				own = more;
			}
			own[found++] = one;
		}
		if (layer->ranges[low].end_byte < ranges[i].end_byte) low++;
		else i++;
	}
	free(ranges);
	*count = found;
	return own;
}

// Parts that are read as one text, such as a page around the statements of a template.
struct combined {
	int language;
	TSRange *ranges;
	uint32_t count, room;
};
#define MOST_COMBINED 8

static bool combine(struct combined *all, int language, const TSRange *ranges, uint32_t count) {
	struct combined *one = all;
	while (one < all + MOST_COMBINED && one->count > 0 && one->language != language) one++;
	if (one == all + MOST_COMBINED) return true;
	one->language = language;
	for (uint32_t i = 0; i < count; i++) {
		// The parser needs them in the order of the text.
		if (one->count > 0 && ranges[i].start_byte < one->ranges[one->count - 1].end_byte) continue;
		if (one->count == one->room) {
			uint32_t room = one->room * 2 + 16;
			TSRange *more = realloc(one->ranges, room * sizeof *more);
			if (!more) return false;
			one->ranges = more, one->room = room;
		}
		one->ranges[one->count++] = ranges[i];
	}
	return true;
}

static struct layer *layer_for(colors *all, struct layer wanted) {
	for (uint32_t i = 1; i < all->layer_count; i++) {
		struct layer *one = &all->layers[i];
		if (one->language == wanted.language && one->depth == wanted.depth && one->from == wanted.from && one->to == wanted.to) return one;
	}
	wanted.is_changed = true;
	return all->layer_count < MOST_LAYERS ? add_layer(all, wanted) : NULL;
}

static void find_layers(colors *all, uint32_t number, uint32_t from, uint32_t to) {
	int depth = all->layers[number].depth;
	const struct query *query = &language_of(all, all->layers[number].language)->inner;
	if (!query->query || query->content == UINT32_MAX || depth + 1 >= MOST_DEPTH) return;
	struct combined combined[MOST_COMBINED] = { 0 };
	ts_query_cursor_set_byte_range(all->cursor, query->has_combined ? 0 : from, query->has_combined ? UINT32_MAX : to);
	ts_query_cursor_exec(all->cursor, query->query, ts_tree_root_node(all->layers[number].tree));
	TSQueryMatch match;
	while (ts_query_cursor_next_match(all->cursor, &match)) {
		const struct pattern *pattern = &query->patterns[match.pattern_index];
		if (!holds(all, pattern, &match)) continue;
		int language = pattern->language ? language_called(all, pattern->language, pattern->language_length) : -1;
		for (uint32_t i = 0; !pattern->language && i < match.capture_count; i++) {
			char name[MOST_MATCHED + 1];
			uint32_t length;
			if (match.captures[i].index == query->name && copy_node(all, match.captures[i].node, name, &length)) language = language_called(all, name, length);
		}
		if (language < 0) continue;
		for (uint32_t i = 0; i < match.capture_count; i++) {
			TSNode node = match.captures[i].node;
			uint32_t start = ts_node_start_byte(node), end = ts_node_end_byte(node);
			if (match.captures[i].index != query->content || start >= end) continue;
			if (!pattern->is_combined && (start >= to || end <= from)) continue;
			uint32_t count = 0;
			TSRange *ranges = ranges_of(node, pattern->includes_children, &count);
			if (ranges) ranges = ranges_in(&all->layers[number], ranges, &count);
			if (!ranges) goto end;
			if (pattern->is_combined) {
				bool done = combine(combined, language, ranges, count);
				free(ranges);
				if (!done) goto end;
				continue;
			}
			struct layer *layer = layer_for(all, (struct layer){ .language = language, .depth = depth + 1, .from = start, .to = end });
			if (!layer) {
				free(ranges);
				goto end;
			}
			set_ranges(layer, ranges, count);
			layer->is_wanted = count > 0;
		}
	}
	for (int i = 0; i < MOST_COMBINED && combined[i].count > 0; i++) {
		struct layer *layer = layer_for(all, (struct layer){ .language = combined[i].language, .depth = depth + 1, .to = all->length });
		if (!layer) break;
		set_ranges(layer, combined[i].ranges, combined[i].count);
		layer->is_wanted = true;
		combined[i].ranges = NULL;
	}
end:
	for (int i = 0; i < MOST_COMBINED; i++) free(combined[i].ranges);
}

static int in_order(const void *one, const void *other) {
	const struct piece *a = one, *b = other;
	if (a->from != b->from) return a->from < b->from ? -1 : 1;
	if (a->depth != b->depth) return a->depth < b->depth ? -1 : 1;
	if (a->to != b->to) return a->to > b->to ? -1 : 1;
	if (a->node != b->node && a->descendants != b->descendants) return a->descendants > b->descendants ? -1 : 1;
	return a->order < b->order ? -1 : a->order > b->order;
}

int colors_find(colors *all, uint32_t from, uint32_t to, unsigned char *room, size_t size) {
	size_t most = size / 12;
	if (to > all->length) to = all->length;
	if (from >= to || all->layer_count == 0 || !all->layers[0].tree) return 0;
	// Those that nobody has seen for long would only take room.
	if (all->layer_count > MOST_LAYERS / 2) forget_layers(all, 1);
	for (uint32_t i = 1; i < all->layer_count; i++) all->layers[i].is_wanted = false;
	all->piece_count = 0;
	find_pieces(all, &all->layers[0], from, to);
	find_layers(all, 0, from, to);
	// Each may find more, which are appended, or are there already from another time.
	for (int depth = 1; depth < MOST_DEPTH; depth++) {
		for (uint32_t i = 1; i < all->layer_count; i++) {
			if (!all->layers[i].is_wanted || all->layers[i].depth != depth || !read_layer(all, &all->layers[i])) continue;
			struct layer one = all->layers[i];
			uint32_t start = one.from > from ? one.from : from, end = one.to < to ? one.to : to;
			find_pieces(all, &one, start, end);
			find_layers(all, i, start, end);
		}
	}
	qsort(all->pieces, all->piece_count, sizeof *all->pieces, in_order);
	// What is open at a place, from the outermost to the innermost, which gives the name.
	uint32_t *open = malloc((all->piece_count + 1) * sizeof *open);
	if (!open) return -1;
	uint32_t depth = 0, count = 0, at = from, last[3] = { 0, 0, 0 };
	for (uint32_t i = 0; i <= all->piece_count; i++) {
		uint32_t next = i < all->piece_count ? all->pieces[i].from : to;
		while (at < next) {
			while (depth > 0 && all->pieces[open[depth - 1]].to <= at) depth--;
			if (depth == 0) break;
			struct piece *top = &all->pieces[open[depth - 1]];
			uint32_t end = top->to < next ? top->to : next;
			if (count == 0 || last[1] != at || last[2] != top->name) {
				if (count == most) {
					free(open);
					return (int)count;
				}
				last[0] = at, last[2] = top->name;
				count++;
			}
			last[1] = end;
			memcpy(room + (size_t)(count - 1) * 12, last, sizeof last);
			at = end;
		}
		at = next;
		if (i < all->piece_count) open[depth++] = i;
	}
	free(open);
	return (int)count;
}
