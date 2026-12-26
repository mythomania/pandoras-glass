// The Recycle Bin (https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nn-shobjidl_core-ifileoperation).
#include "own.h"
#include <shellapi.h>
#include <shobjidl.h>
#include <shlobj.h>

struct win_trashing {
	IFileOperationProgressSink sink; // first, so that one is the other
	LONG users; // Lua and the thread
	LONG is_done;
	int code;
	wchar_t *path;
	char *now;
};

static void leave(win_trashing *trashing)
{
	if (InterlockedDecrement(&trashing->users))
		return;
	free(trashing->path);
	free(trashing->now);
	free(trashing);
}

// What Windows says while it works. It's told on the thread that asked, so nothing here is counted or locked.
static HRESULT STDMETHODCALLTYPE as_one(IFileOperationProgressSink *sink, REFIID id, void **out)
{
	bool is_known = IsEqualIID(id, &IID_IUnknown) || IsEqualIID(id, &IID_IFileOperationProgressSink);
	*out = is_known ? sink : NULL;
	return is_known ? S_OK : E_NOINTERFACE;
}
static ULONG STDMETHODCALLTYPE stay(IFileOperationProgressSink *sink) { (void)sink; return 1; }
static HRESULT STDMETHODCALLTYPE started(IFileOperationProgressSink *sink) { (void)sink; return S_OK; }
static HRESULT STDMETHODCALLTYPE finished(IFileOperationProgressSink *sink, HRESULT result) { (void)sink, (void)result; return S_OK; }
static HRESULT STDMETHODCALLTYPE pre_rename(IFileOperationProgressSink *s, DWORD f, IShellItem *i, LPCWSTR n) { (void)s, (void)f, (void)i, (void)n; return S_OK; }
static HRESULT STDMETHODCALLTYPE post_rename(IFileOperationProgressSink *s, DWORD f, IShellItem *i, LPCWSTR n, HRESULT r, IShellItem *c) { (void)s, (void)f, (void)i, (void)n, (void)r, (void)c; return S_OK; }
static HRESULT STDMETHODCALLTYPE pre_other(IFileOperationProgressSink *s, DWORD f, IShellItem *i, IShellItem *t, LPCWSTR n) { (void)s, (void)f, (void)i, (void)t, (void)n; return S_OK; }
static HRESULT STDMETHODCALLTYPE post_other(IFileOperationProgressSink *s, DWORD f, IShellItem *i, IShellItem *t, LPCWSTR n, HRESULT r, IShellItem *c) { (void)s, (void)f, (void)i, (void)t, (void)n, (void)r, (void)c; return S_OK; }
static HRESULT STDMETHODCALLTYPE pre_new(IFileOperationProgressSink *s, DWORD f, IShellItem *t, LPCWSTR n) { (void)s, (void)f, (void)t, (void)n; return S_OK; }
static HRESULT STDMETHODCALLTYPE post_new(IFileOperationProgressSink *s, DWORD f, IShellItem *t, LPCWSTR n, LPCWSTR m, DWORD a, HRESULT r, IShellItem *c) { (void)s, (void)f, (void)t, (void)n, (void)m, (void)a, (void)r, (void)c; return S_OK; }
static HRESULT STDMETHODCALLTYPE progress(IFileOperationProgressSink *s, UINT all, UINT done) { (void)s, (void)all, (void)done; return S_OK; }

// Without the flag it would be deleted for good, as from a stick, or what is too large.
static HRESULT STDMETHODCALLTYPE pre_delete(IFileOperationProgressSink *sink, DWORD flags, IShellItem *item)
{
	(void)item;
	if (flags & TSF_DELETE_RECYCLE_IF_POSSIBLE)
		return S_OK;
	((win_trashing *)sink)->code = -(int)ERROR_NOT_SUPPORTED;
	return E_ABORT;
}

static HRESULT STDMETHODCALLTYPE post_delete(IFileOperationProgressSink *sink, DWORD flags, IShellItem *item, HRESULT result, IShellItem *now)
{
	win_trashing *trashing = (win_trashing *)sink;
	PWSTR path = NULL;
	(void)flags, (void)item;
	if (SUCCEEDED(result) && now && !trashing->now && IShellItem_GetDisplayName(now, SIGDN_FILESYSPATH, &path) == S_OK)
		trashing->now = own_path_back(path);
	CoTaskMemFree(path);
	return S_OK;
}

static IFileOperationProgressSinkVtbl calls = {
	.QueryInterface = as_one, .AddRef = stay, .Release = stay, .StartOperations = started, .FinishOperations = finished,
	.PreRenameItem = pre_rename, .PostRenameItem = post_rename, .PreMoveItem = pre_other, .PostMoveItem = post_other, .PreCopyItem = pre_other, .PostCopyItem = post_other,
	.PreDeleteItem = pre_delete, .PostDeleteItem = post_delete, .PreNewItem = pre_new, .PostNewItem = post_new,
	.UpdateProgress = progress, .ResetTimer = started, .PauseTimer = started, .ResumeTimer = started,
};

static int code_of(HRESULT result)
{
	if (result == E_NOTIMPL)
		return -(int)ERROR_CALL_NOT_IMPLEMENTED;
	return -(int)(HRESULT_FACILITY(result) == FACILITY_WIN32 ? HRESULT_CODE(result) : ERROR_CANNOT_MAKE);
}

static DWORD WINAPI put(void *given)
{
	win_trashing *trashing = given;
	IFileOperation *operation = NULL;
	IShellItem *item = NULL;
	BOOL is_stopped = FALSE;
	HRESULT result = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
	bool is_begun = SUCCEEDED(result);
	if (is_begun)
		result = CoCreateInstance(&CLSID_FileOperation, NULL, CLSCTX_ALL, &IID_IFileOperation, (void **)&operation);
	if (SUCCEEDED(result))
		result = IFileOperation_SetOperationFlags(operation, FOF_NO_UI | FOFX_RECYCLEONDELETE | FOFX_EARLYFAILURE);
	if (SUCCEEDED(result))
		result = SHCreateItemFromParsingName(trashing->path, NULL, &IID_IShellItem, (void **)&item);
	if (SUCCEEDED(result))
		result = IFileOperation_DeleteItem(operation, item, &trashing->sink);
	if (SUCCEEDED(result))
		result = IFileOperation_PerformOperations(operation);
	if (SUCCEEDED(result))
		IFileOperation_GetAnyOperationsAborted(operation, &is_stopped);
	if (!trashing->code)
		trashing->code = FAILED(result) ? code_of(result) : is_stopped ? -(int)ERROR_CANCELLED : trashing->now ? 0 : -(int)ERROR_FILE_NOT_FOUND;
	if (item)
		IShellItem_Release(item);
	if (operation)
		IFileOperation_Release(operation);
	if (is_begun)
		CoUninitialize();
	InterlockedExchange(&trashing->is_done, 1);
	own_wake(NULL);
	leave(trashing);
	return 0;
}

GIVEN win_trashing *win_trash(const char *path)
{
	static char text[32768 * 3];
	// The shell takes paths as people write them, and none with \\?\ before it.
	int length = win_shown(path, (unsigned char *)text, sizeof text);
	if (length <= 0 || !own_get_port())
		return NULL;
	wchar_t *wide = own_wide(text, length);
	win_trashing *trashing = wide ? calloc(1, sizeof *trashing) : NULL;
	if (!trashing) {
		free(wide);
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	}
	trashing->sink.lpVtbl = &calls;
	trashing->path = wide;
	trashing->users = 2;
	HANDLE thread = CreateThread(NULL, 0, put, trashing, 0, NULL);
	if (!thread) {
		DWORD code = GetLastError();
		trashing->users = 1;
		leave(trashing);
		return own_nothing(code);
	}
	CloseHandle(thread);
	return trashing;
}

GIVEN int win_trash_result(win_trashing *trashing, unsigned char *room, size_t size)
{
	if (!InterlockedCompareExchange(&trashing->is_done, 0, 0))
		return WIN_NOT_YET;
	if (trashing->code)
		return trashing->code;
	return own_give(_strdup(trashing->now), room, size);
}

GIVEN void win_trash_close(win_trashing *trashing)
{
	if (trashing)
		leave(trashing);
}
