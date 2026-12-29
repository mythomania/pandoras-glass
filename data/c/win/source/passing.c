// The clipboard, and what is dragged, on the thread of the windows. What is asked for goes to Lua and back while Windows waits, but not without an end.
#include "own.h"
#include "windows.h"

#define MOST_MS 10000 // after that, whoever asked gets nothing

typedef struct ask {
	struct ask *next;
	int number;
	HANDLE is_answered;
	HGLOBAL answer;
} ask;

typedef struct given {
	struct given *next;
	int number, length;
	unsigned char *bytes;
} given;

typedef struct {
	IDataObject object;
	LONG held;
	UINT count;
	FORMATETC formats[];
} offered;

typedef struct {
	win_window *along;
	offered *offered;
} dragging;

static SRWLOCK lock = SRWLOCK_INIT; // of the two lists, which Lua's thread uses too
static ask *asks;
static given *givens;
static int last_ask, last_given;
static bool is_offering; // it's us who empty the clipboard
// What is over a window of ours, or was let go there and is still read.
static IDataObject *over;
static offered *is_dragged; // what is dragged from here
static win_window *along;
static POINTL last_at;
static volatile LONG would_take;
static HANDLE is_read;

static HGLOBAL global_of(const void *bytes, size_t length)
{
	HGLOBAL global = GlobalAlloc(GMEM_MOVEABLE, length ? length : 1);
	void *to = global ? GlobalLock(global) : NULL;
	if (!to)
		return NULL;
	memcpy(to, bytes, length);
	GlobalUnlock(global);
	return global;
}

// What Lua gives for it, or NULL.
static HGLOBAL ask_for(int format, bool is_drag)
{
	ask one = { .number = ++last_ask, .is_answered = CreateEventW(NULL, TRUE, FALSE, NULL) };
	if (!one.is_answered)
		return NULL;
	AcquireSRWLockExclusive(&lock);
	one.next = asks;
	asks = &one;
	ReleaseSRWLockExclusive(&lock);
	double numbers[6] = { one.number, format, is_drag };
	own_say(WIN_ASKED, NULL, numbers, NULL);
	own_wait_there(one.is_answered, MOST_MS);
	AcquireSRWLockExclusive(&lock);
	for (ask **at = &asks; *at; at = &(*at)->next)
		if (*at == &one) {
			*at = one.next;
			break;
		}
	ReleaseSRWLockExclusive(&lock);
	CloseHandle(one.is_answered);
	return one.answer;
}

GIVEN int win_answer(int number, const unsigned char *bytes, size_t length, int is_there)
{
	AcquireSRWLockExclusive(&lock);
	ask *one = asks;
	while (one && one->number != number)
		one = one->next;
	if (one && !one->answer) {
		one->answer = is_there ? global_of(bytes, length) : NULL;
		SetEvent(one->is_answered);
	}
	ReleaseSRWLockExclusive(&lock);
	return 0;
}

// The clipboard -----------------------------------------------------------------------------------

static bool open_clipboard(void)
{
	// Others have it for a moment.
	for (int times = 0; times < 20; times++) {
		if (OpenClipboard(own_desk))
			return true;
		Sleep(5);
	}
	return false;
}

typedef struct {
	const double *formats;
	size_t count;
	const unsigned char *bytes;
	int format;
} passed;

static int offer_there(void *with)
{
	passed *p = with;
	if (!open_clipboard())
		return own_failure();
	is_offering = true;
	bool is_empty = EmptyClipboard();
	is_offering = false;
	for (size_t at = 0; is_empty && at < p->count; at++)
		SetClipboardData((UINT)p->formats[at], NULL);
	CloseClipboard();
	return is_empty ? 0 : own_failure();
}

GIVEN int win_offer(const double *formats, size_t count)
{
	passed p = { .formats = formats, .count = count };
	return own_there(offer_there, &p);
}

static int leave_there(void *with)
{
	passed *p = with;
	if (GetClipboardOwner() != own_desk)
		return 0;
	if (!open_clipboard())
		return own_failure();
	HGLOBAL global = global_of(p->bytes, p->count);
	bool is_there = global && SetClipboardData((UINT)p->format, global);
	if (global && !is_there)
		GlobalFree(global);
	CloseClipboard();
	return is_there ? 0 : own_failure();
}

GIVEN int win_leave(int format, const unsigned char *bytes, size_t length)
{
	passed p = { .format = format, .bytes = bytes, .count = length };
	return own_there(leave_there, &p);
}

GIVEN int win_offered(double *formats, size_t count)
{
	UINT there = 0, room[256];
	if (!GetUpdatedClipboardFormats(room, 256, &there))
		return own_failure();
	for (UINT at = 0; at < there && at < count && at < 256; at++)
		formats[at] = room[at];
	return (int)there;
}

GIVEN int win_format(const char *name)
{
	wchar_t *wide = own_wide(name, -1);
	UINT format = wide ? RegisterClipboardFormatW(wide) : 0;
	free(wide);
	return format ? (int)format : own_failure();
}

GIVEN int win_format_name(int format, unsigned char *room, size_t size)
{
	wchar_t name[256];
	int length = GetClipboardFormatNameW((UINT)format, name, 256);
	return length ? own_give(own_text(name, length), room, size) : own_failure();
}

// Reading -----------------------------------------------------------------------------------------

static void give(int number, const void *bytes, int length)
{
	given *one = length >= 0 ? calloc(1, sizeof *one) : NULL;
	if (one && !(one->bytes = malloc(length ? length : 1))) {
		free(one);
		one = NULL;
	}
	if (one) {
		memcpy(one->bytes, bytes, length);
		one->number = number, one->length = length;
		AcquireSRWLockExclusive(&lock);
		one->next = givens;
		givens = one;
		ReleaseSRWLockExclusive(&lock);
	}
	double numbers[6] = { number, one ? length : -1 };
	own_say(WIN_GIVEN, NULL, numbers, NULL);
}

static void give_global(int number, HGLOBAL global)
{
	void *bytes = global ? GlobalLock(global) : NULL;
	SIZE_T size = bytes ? GlobalSize(global) : 0;
	give(number, bytes, bytes && size <= INT_MAX ? (int)size : -1);
	if (bytes)
		GlobalUnlock(global);
}

static void give_dragged(int number, int format)
{
	FORMATETC wanted = { (CLIPFORMAT)format, NULL, DVASPECT_CONTENT, -1, TYMED_HGLOBAL | TYMED_ISTREAM };
	STGMEDIUM medium = { 0 };
	IDataObject *from = over;
	if (!from || FAILED(IDataObject_GetData(from, &wanted, &medium))) {
		give(number, NULL, -1);
		return;
	}
	if (medium.tymed == TYMED_ISTREAM) {
		HGLOBAL global = NULL;
		STATSTG about;
		LARGE_INTEGER start = { 0 };
		ULONG got = 0;
		void *to = NULL;
		if (SUCCEEDED(IStream_Stat(medium.pstm, &about, STATFLAG_NONAME)) && about.cbSize.QuadPart <= INT_MAX && (global = GlobalAlloc(GMEM_MOVEABLE, about.cbSize.QuadPart ? about.cbSize.QuadPart : 1)))
			to = GlobalLock(global);
		if (to) {
			IStream_Seek(medium.pstm, start, STREAM_SEEK_SET, NULL);
			bool is_whole = SUCCEEDED(IStream_Read(medium.pstm, to, (ULONG)about.cbSize.QuadPart, &got)) && got == about.cbSize.QuadPart;
			give(number, to, is_whole ? (int)got : -1);
			GlobalUnlock(global);
		} else
			give(number, NULL, -1);
		if (global)
			GlobalFree(global);
	} else
		give_global(number, medium.hGlobal);
	ReleaseStgMedium(&medium);
}

GIVEN int win_ask(int format, int is_drag)
{
	int number = ++last_given;
	return own_there_later(OWN_ASK, number, (format & 0xFFFF) | (is_drag ? 1 << 16 : 0)) ? number : own_failure();
}

GIVEN int win_take(int number, unsigned char *room, size_t size)
{
	given *one = NULL;
	AcquireSRWLockExclusive(&lock);
	for (given **at = &givens; *at; at = &(*at)->next)
		if ((*at)->number == number) {
			one = *at;
			if ((size_t)one->length <= size)
				*at = one->next;
			break;
		}
	ReleaseSRWLockExclusive(&lock);
	if (!one)
		return -ERROR_NOT_FOUND;
	int length = one->length;
	if ((size_t)length <= size) {
		memcpy(room, one->bytes, length);
		free(one->bytes);
		free(one);
	}
	return length;
}

// What is dragged over a window -------------------------------------------------------------------

static win_window *window_of(IDropTarget *target)
{
	return CONTAINING_RECORD(target, win_window, target);
}

static char *formats_of(IDataObject *object)
{
	IEnumFORMATETC *each = NULL;
	char *text = calloc(1, 1);
	size_t length = 0;
	FORMATETC one;
	if (FAILED(IDataObject_EnumFormatEtc(object, DATADIR_GET, &each)) || !each)
		return text;
	while (text && IEnumFORMATETC_Next(each, 1, &one, NULL) == S_OK) {
		if (one.ptd)
			CoTaskMemFree(one.ptd);
		if (!(one.tymed & (TYMED_HGLOBAL | TYMED_ISTREAM)))
			continue;
		char *longer = realloc(text, length + 16);
		if (!longer)
			break;
		text = longer;
		length += (size_t)sprintf(text + length, "%u ", (unsigned)one.cfFormat);
	}
	IEnumFORMATETC_Release(each);
	return text;
}

static void say_over(win_window *window, POINTL where, int what, char *formats)
{
	POINT at = { where.x, where.y };
	ScreenToClient(window->hwnd, &at);
	double numbers[6] = { at.x, at.y, what, is_dragged && over == &is_dragged->object };
	last_at = where;
	own_say(WIN_DRAGGED_OVER, window, numbers, formats);
}

static void let_over(void)
{
	IDataObject *was = over;
	over = NULL;
	if (was)
		IDataObject_Release(was);
}

// It's never moved, as then the other program would take its own away.
static DWORD effect_of(DWORD allowed)
{
	return !would_take ? DROPEFFECT_NONE : allowed & DROPEFFECT_COPY ? DROPEFFECT_COPY : allowed & DROPEFFECT_LINK;
}

static HRESULT STDMETHODCALLTYPE target_query(IDropTarget *self, REFIID id, void **out)
{
	if (!IsEqualIID(id, &IID_IUnknown) && !IsEqualIID(id, &IID_IDropTarget)) {
		*out = NULL;
		return E_NOINTERFACE;
	}
	*out = self;
	return S_OK;
}

// It's a part of its window, which takes it back before it goes.
static ULONG STDMETHODCALLTYPE target_hold(IDropTarget *self)
{
	(void)self;
	return 1;
}

static HRESULT STDMETHODCALLTYPE target_enter(IDropTarget *self, IDataObject *object, DWORD keys, POINTL at, DWORD *effect)
{
	(void)keys;
	let_over();
	IDataObject_AddRef(object);
	over = object;
	would_take = 0;
	say_over(window_of(self), at, 0, formats_of(object));
	*effect = DROPEFFECT_NONE;
	return S_OK;
}

static HRESULT STDMETHODCALLTYPE target_over(IDropTarget *self, DWORD keys, POINTL at, DWORD *effect)
{
	(void)keys;
	if (at.x != last_at.x || at.y != last_at.y)
		say_over(window_of(self), at, 1, NULL);
	*effect = effect_of(*effect);
	return S_OK;
}

static HRESULT STDMETHODCALLTYPE target_leave(IDropTarget *self)
{
	say_over(window_of(self), last_at, 2, NULL);
	let_over();
	return S_OK;
}

static HRESULT STDMETHODCALLTYPE target_drop(IDropTarget *self, IDataObject *object, DWORD keys, POINTL at, DWORD *effect)
{
	(void)object, (void)keys;
	*effect = effect_of(*effect);
	if (!is_read)
		is_read = CreateEventW(NULL, TRUE, FALSE, NULL);
	ResetEvent(is_read);
	say_over(window_of(self), at, 3, NULL);
	// It's only there until this returns.
	own_wait_there(is_read, MOST_MS);
	let_over();
	return S_OK;
}

IDropTargetVtbl own_target = { target_query, target_hold, target_hold, target_enter, target_over, target_leave, target_drop };

GIVEN int win_drag_take(int would)
{
	InterlockedExchange(&would_take, would != 0);
	return 0;
}

GIVEN int win_drag_done(void)
{
	if (is_read)
		SetEvent(is_read);
	return 0;
}

// What is dragged from here -----------------------------------------------------------------------

static HRESULT STDMETHODCALLTYPE offered_query(IDataObject *self, REFIID id, void **out)
{
	if (!IsEqualIID(id, &IID_IUnknown) && !IsEqualIID(id, &IID_IDataObject)) {
		*out = NULL;
		return E_NOINTERFACE;
	}
	*out = self;
	IDataObject_AddRef(self);
	return S_OK;
}

static ULONG STDMETHODCALLTYPE offered_hold(IDataObject *self)
{
	return (ULONG)InterlockedIncrement(&CONTAINING_RECORD(self, offered, object)->held);
}

static ULONG STDMETHODCALLTYPE offered_let(IDataObject *self)
{
	offered *own = CONTAINING_RECORD(self, offered, object);
	LONG left = InterlockedDecrement(&own->held);
	if (!left)
		free(own);
	return (ULONG)left;
}

static HRESULT STDMETHODCALLTYPE offered_has(IDataObject *self, FORMATETC *wanted)
{
	offered *own = CONTAINING_RECORD(self, offered, object);
	for (UINT at = 0; at < own->count; at++)
		if (own->formats[at].cfFormat == wanted->cfFormat && (wanted->tymed & TYMED_HGLOBAL))
			return S_OK;
	return DV_E_FORMATETC;
}

static HRESULT STDMETHODCALLTYPE offered_get(IDataObject *self, FORMATETC *wanted, STGMEDIUM *medium)
{
	memset(medium, 0, sizeof *medium);
	if (offered_has(self, wanted) != S_OK)
		return DV_E_FORMATETC;
	// Another program may ask long after it was let go, when nobody here has it any more.
	medium->hGlobal = is_dragged == CONTAINING_RECORD(self, offered, object) ? ask_for(wanted->cfFormat, true) : NULL;
	medium->tymed = medium->hGlobal ? TYMED_HGLOBAL : TYMED_NULL;
	return medium->hGlobal ? S_OK : DV_E_FORMATETC;
}

static HRESULT STDMETHODCALLTYPE offered_get_here(IDataObject *self, FORMATETC *wanted, STGMEDIUM *medium)
{
	(void)self, (void)wanted, (void)medium;
	return E_NOTIMPL;
}

static HRESULT STDMETHODCALLTYPE offered_same(IDataObject *self, FORMATETC *wanted, FORMATETC *same)
{
	(void)self, (void)wanted;
	same->ptd = NULL;
	return E_NOTIMPL;
}

static HRESULT STDMETHODCALLTYPE offered_set(IDataObject *self, FORMATETC *format, STGMEDIUM *medium, BOOL is_theirs)
{
	(void)self, (void)format, (void)medium, (void)is_theirs;
	return E_NOTIMPL;
}

static HRESULT STDMETHODCALLTYPE offered_each(IDataObject *self, DWORD which, IEnumFORMATETC **each)
{
	offered *own = CONTAINING_RECORD(self, offered, object);
	*each = NULL;
	return which == DATADIR_GET ? SHCreateStdEnumFmtEtc(own->count, own->formats, each) : E_NOTIMPL;
}

static HRESULT STDMETHODCALLTYPE offered_advise(IDataObject *self, FORMATETC *format, DWORD how, IAdviseSink *sink, DWORD *number)
{
	(void)self, (void)format, (void)how, (void)sink, (void)number;
	return OLE_E_ADVISENOTSUPPORTED;
}

static HRESULT STDMETHODCALLTYPE offered_unadvise(IDataObject *self, DWORD number)
{
	(void)self, (void)number;
	return OLE_E_ADVISENOTSUPPORTED;
}

static HRESULT STDMETHODCALLTYPE offered_advised(IDataObject *self, IEnumSTATDATA **each)
{
	(void)self, (void)each;
	return OLE_E_ADVISENOTSUPPORTED;
}

static IDataObjectVtbl offered_methods = { offered_query, offered_hold, offered_let, offered_get, offered_get_here, offered_has, offered_same, offered_set, offered_each, offered_advise,
	offered_unadvise, offered_advised };

static HRESULT STDMETHODCALLTYPE source_query(IDropSource *self, REFIID id, void **out)
{
	if (!IsEqualIID(id, &IID_IUnknown) && !IsEqualIID(id, &IID_IDropSource)) {
		*out = NULL;
		return E_NOINTERFACE;
	}
	*out = self;
	return S_OK;
}

static ULONG STDMETHODCALLTYPE source_hold(IDropSource *self)
{
	(void)self;
	return 1;
}

static HRESULT STDMETHODCALLTYPE source_goes_on(IDropSource *self, BOOL is_escaped, DWORD keys)
{
	(void)self;
	HRESULT result = is_escaped ? DRAGDROP_S_CANCEL : keys & (MK_LBUTTON | MK_RBUTTON | MK_MBUTTON) ? S_OK : DRAGDROP_S_DROP;
	// The other program can take its time with what it got, such as to ask somebody something.
	if (result != S_OK && along && along->hwnd)
		ShowWindow(along->hwnd, SW_HIDE);
	return result;
}

static HRESULT STDMETHODCALLTYPE source_feedback(IDropSource *self, DWORD effect)
{
	(void)self, (void)effect;
	POINT at;
	if (along && along->hwnd && GetCursorPos(&at))
		SetWindowPos(along->hwnd, HWND_TOPMOST, at.x, at.y, 0, 0, SWP_NOSIZE | SWP_NOACTIVATE);
	return DRAGDROP_S_USEDEFAULTCURSORS;
}

static IDropSourceVtbl source_methods = { source_query, source_hold, source_hold, source_goes_on, source_feedback };
static IDropSource source = { &source_methods };

void own_forget(win_window *window)
{
	if (along == window)
		along = NULL;
}

static void drag_there(dragging *drag)
{
	DWORD effect = DROPEFFECT_NONE;
	HRESULT how = DRAGDROP_S_CANCEL;
	bool is_pressed = GetAsyncKeyState(VK_LBUTTON) < 0 || GetAsyncKeyState(VK_RBUTTON) < 0 || GetAsyncKeyState(VK_MBUTTON) < 0;
	if (is_pressed && !is_dragged) {
		is_dragged = drag->offered;
		along = drag->along;
		ReleaseCapture();
		how = DoDragDrop(&drag->offered->object, &source, DROPEFFECT_COPY, &effect);
		is_dragged = NULL;
		along = NULL;
	}
	IDataObject_Release(&drag->offered->object);
	double numbers[6] = { how == DRAGDROP_S_DROP && effect != DROPEFFECT_NONE };
	// Its window may be closed by now.
	own_say(WIN_DRAG_ENDED, NULL, numbers, NULL);
	free(drag);
}

GIVEN int win_drag(const double *formats, size_t count, win_window *goes_along)
{
	dragging *drag = calloc(1, sizeof *drag);
	offered *own = calloc(1, sizeof *own + count * sizeof(FORMATETC));
	if (!drag || !own) {
		free(drag);
		free(own);
		return -ERROR_NOT_ENOUGH_MEMORY;
	}
	own->object.lpVtbl = &offered_methods;
	own->held = 1;
	own->count = (UINT)count;
	for (size_t at = 0; at < count; at++)
		own->formats[at] = (FORMATETC){ (CLIPFORMAT)formats[at], NULL, DVASPECT_CONTENT, -1, TYMED_HGLOBAL };
	drag->along = goes_along, drag->offered = own;
	if (own_there_later(OWN_DRAG, 0, (LPARAM)drag))
		return 0;
	free(own);
	free(drag);
	return own_failure();
}

bool own_desk_passing(UINT message, WPARAM wparam, LPARAM lparam)
{
	switch (message) {
	case OWN_ASK:
		if (lparam & 1 << 16)
			give_dragged((int)wparam, (int)(lparam & 0xFFFF));
		else if (open_clipboard()) {
			give_global((int)wparam, GetClipboardData((UINT)lparam));
			CloseClipboard();
		} else
			give((int)wparam, NULL, -1);
		return true;
	case OWN_DRAG:
		drag_there((dragging *)lparam);
		return true;
	case WM_RENDERFORMAT: {
		HGLOBAL answer = ask_for((int)wparam, false);
		if (answer && !SetClipboardData((UINT)wparam, answer))
			GlobalFree(answer);
		return true;
	}
	case WM_DESTROYCLIPBOARD:
		if (!is_offering)
			own_say(WIN_OFFER_GONE, NULL, NULL, NULL);
		return true;
	}
	return false;
}
