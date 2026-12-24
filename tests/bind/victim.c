/* Aborts as soon as something was done to it that core.lua has to prevent: an object that is used after it was freed, memory
   that changed or went away while an object needs it, a callback that is gone. Freed objects are kept, so that their mark
   shows, or with REUSE given back, so that others get their addresses. Built without any header but its own: see tests/bind/victim.sh. */
#include "victim.h"

void *malloc(unsigned long);
void free(void *);
void abort(void);
long write(int, const void *, unsigned long);

enum { BOX = 0x1b0c5, GROUP = 0x96009, HOOKS = 0x400c5, DEAD = 0xdead };

struct v_box { unsigned mark, references; const unsigned char *bytes; unsigned length, sum; v_bool_t owns, may_change; v_box_t *inner; };
struct v_group { unsigned mark, count, busy; v_box_t *boxes[8]; v_item_t item; unsigned grown; };
struct v_hooks { unsigned mark, busy; v_visit_t visit; v_note_t note; };

static unsigned alive;
static v_box_t empty = { BOX, 1, (const unsigned char *) "", 0, 0, 0, 0, 0 };

static void fail(const char *why)
{
	unsigned long length = 0;
	while (why[length]) length++;
	write(2, "victim: ", 8);
	write(2, why, length);
	write(2, "\n", 1);
	abort();
}

static unsigned sum(const unsigned char *bytes, unsigned length)
{
	unsigned value = 7;
	for (unsigned i = 0; i < length; i++) value = value * 31 + bytes[i];
	return value;
}

static void check_box(v_box_t *box)
{
	if (!box || box->mark != BOX) fail("no box, or one that was freed");
	if (!box->may_change && sum(box->bytes, box->length) != box->sum) fail("the memory of a box changed");
}

static void check_group(v_group_t *group)
{
	if (!group || group->mark != GROUP) fail("no group, or one that was freed");
	if (group->item.weight != 42 || group->item.kind != 7) fail("the item of a group changed");
	for (unsigned i = 0; i < group->count; i++) check_box(group->boxes[i]);
}

static void check_hooks(v_hooks_t *hooks)
{
	if (!hooks || hooks->mark != HOOKS) fail("no hooks, or some that were freed");
}

static v_box_t *new_box(const unsigned char *bytes, unsigned length)
{
	if (!length) return &empty;
	v_box_t *box = malloc(sizeof *box);
	*box = (v_box_t) { BOX, 1, bytes, length, sum(bytes, length), 0, 0, 0 };
	alive++;
	return box;
}

v_box_t *v_box_create(const unsigned char *bytes, unsigned length) { return new_box(bytes, length); }

v_box_t *v_box_shared(unsigned char *bytes, unsigned length)
{
	v_box_t *box = new_box(bytes, length);
	if (length) box->may_change = 1;
	return box;
}

v_box_t *v_box_copy(const unsigned char *bytes, unsigned length)
{
	unsigned char *own = malloc(length + 1);
	for (unsigned i = 0; i < length; i++) own[i] = bytes[i];
	v_box_t *box = new_box(own, length);
	if (length) box->owns = 1;
	else free(own);
	return box;
}

void v_box_destroy(v_box_t *box)
{
	check_box(box);
	if (box == &empty) return;
	if (--box->references) return;
	if (box->may_change)
		for (unsigned i = 0; i < box->length; i++) ((unsigned char *) box->bytes)[i]++;
	if (box->owns) free((void *) box->bytes);
	if (box->inner) v_box_destroy(box->inner);
	box->mark = DEAD;
#ifdef REUSE
	free(box);
#endif
	alive--;
}

v_box_t *v_box_empty(void) { return &empty; }

unsigned v_box_sum(v_box_t *box)
{
	check_box(box);
	return sum(box->bytes, box->length);
}

const unsigned char *v_box_bytes(v_box_t *box, unsigned *length)
{
	check_box(box);
	*length = box->length;
	return box->bytes;
}

v_bool_t v_box_fill(v_box_t *box, unsigned char *out, unsigned *length)
{
	check_box(box);
	unsigned count = box->length < *length ? box->length : *length;
	for (unsigned i = 0; i < count; i++) out[i] = box->bytes[i];
	for (unsigned i = count; i < *length; i++) out[i] = 0xee;
	*length = count;
	return count == box->length;
}

int v_box_first(v_box_t *box, unsigned *first, unsigned *last)
{
	check_box(box);
	if (!box->length) return -1;
	*first = box->bytes[0];
	*last = box->bytes[box->length - 1];
	return 0;
}

const char *v_box_name(v_box_t *box)
{
	static char name[] = "box 0";
	check_box(box);
	name[4] = '0' + box->references % 10;
	return name;
}

v_box_t *v_box_inner(v_box_t *box)
{
	check_box(box);
	return box->inner;
}

/* With an inner one. */
static v_box_t *own_box(unsigned char first)
{
	unsigned char bytes[3] = { first, 1, 2 };
	v_box_t *box = v_box_copy(bytes, 3);
	box->inner = v_box_copy(bytes, 2);
	return box;
}

v_group_t *v_group_create(void)
{
	v_group_t *group = malloc(sizeof *group);
	*group = (v_group_t) { GROUP, 0, 0, { 0 }, { 42, 0.5f, 7 }, 0 };
	alive++;
	return group;
}

void v_group_destroy(v_group_t *group)
{
	check_group(group);
	if (group->busy) fail("a group was freed while it is used");
	for (unsigned i = 0; i < group->count; i++) v_box_destroy(group->boxes[i]);
	group->mark = DEAD;
#ifdef REUSE
	free(group);
#endif
	alive--;
}

v_bool_t v_group_add(v_group_t *group, v_box_t *box)
{
	check_group(group);
	check_box(box);
	if (group->busy) fail("a group was changed while it is used");
	if (group->count == 8) return 0;
	if (box != &empty) box->references++;
	group->boxes[group->count++] = box;
	return 1;
}

v_bool_t v_group_grow(v_group_t *group)
{
	check_group(group);
	if (group->busy) fail("a group was changed while it is used");
	if (group->count == 8) return 0;
	group->boxes[group->count++] = own_box(group->count);
	group->grown++;
	return 1;
}

const v_item_t *v_group_item(v_group_t *group)
{
	check_group(group);
	return group->count ? &group->item : 0;
}

const char *v_group_label(v_group_t *group)
{
	check_group(group);
	return group->count ? "full" : 0;
}

v_box_t *v_group_get(v_group_t *group, unsigned index)
{
	check_group(group);
	if (index >= group->count) return 0;
	if (group->boxes[index] != &empty) group->boxes[index]->references++;
	return group->boxes[index];
}

v_box_t *v_group_peek(v_group_t *group, unsigned index)
{
	check_group(group);
	return index < group->count ? group->boxes[index] : 0;
}

unsigned v_group_count(v_group_t *group)
{
	check_group(group);
	return group->count;
}

int v_group_visit(v_group_t *group, v_visit_t visit, void *data)
{
	int total = 0;
	check_group(group);
	group->busy++;
	for (unsigned i = 0; i < group->count; i++) {
		int answer = visit(group->boxes[i], i, data);
		check_group(group);
		if (answer < 0) break;
		total += answer & 15;
	}
	group->busy--;
	return total;
}

int v_call(v_visit_t visit, void *data) { return visit(0, 0, data); }

int v_group_finish(v_group_t *group)
{
	int count = group->count;
	v_group_destroy(group);
	return count;
}

v_hooks_t *v_hooks_create(void)
{
	v_hooks_t *hooks = malloc(sizeof *hooks);
	*hooks = (v_hooks_t) { HOOKS, 0, 0, 0 };
	alive++;
	return hooks;
}

void v_hooks_destroy(v_hooks_t *hooks)
{
	check_hooks(hooks);
	if (hooks->busy) fail("hooks were freed while they are used");
	hooks->mark = DEAD;
#ifdef REUSE
	free(hooks);
#endif
	alive--;
}

void v_hooks_on_visit(v_hooks_t *hooks, v_visit_t visit, void *data)
{
	check_hooks(hooks);
	if (hooks->busy) fail("hooks were changed while they are used");
	hooks->visit = visit;
}

void v_hooks_on_note(v_hooks_t *hooks, v_note_t note, void *data)
{
	check_hooks(hooks);
	if (hooks->busy) fail("hooks were changed while they are used");
	hooks->note = note;
}

/* Shows its own boxes, those of the group, and new ones. */
int v_hooks_run(v_hooks_t *hooks, v_group_t *group, unsigned rounds)
{
	int total = 0;
	check_hooks(hooks);
	check_group(group);
	hooks->busy++;
	group->busy++;
	for (unsigned i = 0; i < rounds; i++) {
		v_item_t items[2] = { { i, 0.5f, 1 }, { 2, 0.25f, 3 } };
		if (hooks->note) hooks->note(i % 2 ? "odd" : 0, items, i % 3, 0);
		if (hooks->visit && group->count) total += hooks->visit(group->boxes[i % group->count], i, 0) & 15;
		if (hooks->visit) {
			/* One that points into the group's memory. */
			v_box_t *own = i % 2 && group->count ? new_box(group->boxes[0]->bytes, group->boxes[0]->length) : own_box(i);
			if (i % 2 && group->count && own != &empty) own->may_change = group->boxes[0]->may_change;
			total += hooks->visit(own, i, 0) & 15;
			v_box_destroy(own);
		}
		check_hooks(hooks);
		check_group(group);
	}
	group->busy--;
	hooks->busy--;
	return total;
}

long v_items_sum(const v_item_t *items, unsigned count)
{
	long total = 0;
	for (unsigned i = 0; i < count; i++) total += items[i].weight + (long) (items[i].share * 4) + items[i].kind;
	return total;
}

void v_items_fill(v_item_t *items, unsigned count)
{
	for (unsigned i = 0; i < count; i++) items[i] = (v_item_t) { (int) i, i / 2.0f, 9 };
}

void v_add(float *to, const float *from, unsigned count)
{
	if (count && to < from + count && from < to + count) fail("two memories overlap");
	for (unsigned i = 0; i < count; i++) to[i] += from[i];
}

long v_gather(const v_slice_t *slices, unsigned count)
{
	long total = 0;
	for (unsigned i = 0; i < count; i++) {
		for (unsigned long j = 0; j < slices[i].size; j++) total += slices[i].bytes[j];
	}
	return total;
}

long v_scatter(const v_slice_t *slices, unsigned count, int value)
{
	long total = 0;
	for (unsigned i = 0; i < count; i++) {
		for (unsigned long j = 0; j < slices[i].size; j++) slices[i].bytes[j] = value;
		total += slices[i].size;
	}
	return total;
}

int v_flags(unsigned flags, int mode, float share)
{
	if (flags & ~31u || (flags & 24) % 24 || mode < -1 || mode > 5 || !(share >= 0 && share <= 1)) fail("a number that isn't allowed");
	return flags * 10 + mode;
}

void v_lie(unsigned char *out, unsigned *length) { ++*length; }

int v_box_at(v_box_t *box, unsigned index, unsigned *length)
{
	check_box(box);
	*length = box->length;
	return index < box->length ? box->bytes[index] : -5;
}

unsigned long v_sum(const unsigned char *bytes, unsigned length) { return length ? sum(bytes, length) : -6ul; }
unsigned v_is_error(unsigned long result) { return result > -100ul; }
int v_reason(unsigned long result) { return result > -100ul ? -result : 0; }

unsigned v_group_grown(v_group_t *group)
{
	check_group(group);
	if (!group->grown) fail("a group was used before it was ready");
	return group->grown;
}

unsigned v_alive(void) { return alive; }
