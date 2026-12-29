// One stream of samples to the speaker, by WASAPI in shared mode. win.h says what each function does. Each has a thread of its own, as Windows wants more every few milliseconds, and Lua may take
// its time: that writes into a ring, of which the thread takes. https://learn.microsoft.com/en-us/windows/win32/coreaudio/wasapi
#include "own.h"
#include <initguid.h>
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <ksmedia.h>

// KSDATAFORMAT_SUBTYPE_IEEE_FLOAT
static const GUID FLOATS = { 3, 0, 0x10, { 0x80, 0, 0, 0xAA, 0, 0x38, 0x9B, 0x71 } };

// How much the device has at most (100 ns), and how often it's looked whether another speaker was chosen.
#define AHEAD 200000
#define LOOK_MS 1000

struct win_sound {
	LONG users; // Lua, and the thread
	CRITICAL_SECTION lock;
	HANDLE ends;
	int channels, rate;
	double delay_ms;
	// All below: under the lock. code: why it's over, or 0
	DWORD code;
	bool is_over, is_resting, is_told, wants_room, has_played;
	float *ring;
	size_t size, from, count, lost;
	// In frames since the device began: what it was given, up to where that was sound, and what is heard at heard_at (100 ns).
	unsigned long long given, real, heard, heard_at;
};

static void let_go(win_sound *sound)
{
	if (InterlockedDecrement(&sound->users))
		return;
	DeleteCriticalSection(&sound->lock);
	CloseHandle(sound->ends);
	free(sound->ring);
	free(sound);
}

static unsigned long long now_100ns(void)
{
	LARGE_INTEGER now, second;
	QueryPerformanceCounter(&now);
	QueryPerformanceFrequency(&second);
	return (unsigned long long)((double)now.QuadPart * 1e7 / (double)second.QuadPart);
}

static wchar_t *speaker(IMMDeviceEnumerator *all, IMMDevice **device)
{
	wchar_t *id = NULL;
	*device = NULL;
	if (SUCCEEDED(IMMDeviceEnumerator_GetDefaultAudioEndpoint(all, eRender, eMultimedia, device)) && FAILED(IMMDevice_GetId(*device, &id)))
		id = NULL;
	return id;
}

// Hands on what there is, and silence for the rest. Under the lock.
static void fill(win_sound *sound, float *room, UINT32 frames)
{
	UINT32 taken = sound->count < frames ? (UINT32)sound->count : frames;
	size_t channels = (size_t)sound->channels;
	for (UINT32 done = 0; done < taken;) {
		size_t part = sound->size - sound->from;
		if (part > taken - done)
			part = taken - done;
		memcpy(room + done * channels, sound->ring + sound->from * channels, part * channels * sizeof *room);
		sound->from = (sound->from + part) % sound->size, done += (UINT32)part;
	}
	memset(room + taken * channels, 0, (frames - taken) * channels * sizeof *room);
	sound->count -= taken;
	if (taken)
		sound->real = sound->given + taken, sound->has_played = true;
	if (taken < frames && sound->has_played && !sound->is_resting)
		sound->lost += frames - taken;
	sound->given += frames;
}

static HRESULT play(win_sound *sound, IMMDevice *device, IMMDeviceEnumerator *all, const wchar_t *id)
{
	IAudioClient *client = NULL;
	IAudioRenderClient *render = NULL;
	IAudioClock *clock = NULL;
	WAVEFORMATEX *own = NULL;
	UINT64 second = 0;
	UINT32 size = 0;
	HANDLE wants = CreateEventW(NULL, FALSE, FALSE, NULL);
	HRESULT result = wants ? IMMDevice_Activate(device, &IID_IAudioClient, CLSCTX_ALL, NULL, (void **)&client) : E_OUTOFMEMORY;
	if (SUCCEEDED(result))
		result = IAudioClient_GetMixFormat(client, &own);
	if (SUCCEEDED(result)) {
		// The device's rate, and our channels: Windows makes of them what the speaker has.
		static const DWORD PLACES[] = { [1] = 0x4, [2] = 0x3, [6] = 0x3F, [8] = 0x63F };
		WORD frame = (WORD)(sound->channels * 4);
		WAVEFORMATEXTENSIBLE wanted = { .Format = { WAVE_FORMAT_EXTENSIBLE, (WORD)sound->channels, own->nSamplesPerSec, own->nSamplesPerSec * frame, frame, 32, sizeof wanted - sizeof wanted.Format },
			.Samples.wValidBitsPerSample = 32, .dwChannelMask = PLACES[sound->channels], .SubFormat = FLOATS };
		result = IAudioClient_Initialize(client, AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_EVENTCALLBACK | AUDCLNT_STREAMFLAGS_AUTOCONVERTPCM | AUDCLNT_STREAMFLAGS_SRC_DEFAULT_QUALITY, AHEAD, 0, &wanted.Format, NULL);
		sound->rate = (int)own->nSamplesPerSec;
		CoTaskMemFree(own);
	}
	if (SUCCEEDED(result))
		result = IAudioClient_SetEventHandle(client, wants);
	if (SUCCEEDED(result))
		result = IAudioClient_GetBufferSize(client, &size);
	if (SUCCEEDED(result))
		result = IAudioClient_GetService(client, &IID_IAudioRenderClient, (void **)&render);
	if (SUCCEEDED(result))
		result = IAudioClient_GetService(client, &IID_IAudioClock, (void **)&clock);
	if (SUCCEEDED(result))
		result = IAudioClock_GetFrequency(clock, &second);
	if (SUCCEEDED(result)) {
		size_t frames = (size_t)(sound->rate * sound->delay_ms / 1000) + 1;
		float *ring = calloc(frames * sound->channels, sizeof *ring);
		EnterCriticalSection(&sound->lock);
		sound->ring = ring, sound->size = frames, sound->wants_room = false;
		if (!ring)
			result = E_OUTOFMEMORY;
		LeaveCriticalSection(&sound->lock);
	}
	bool is_playing = false;
	double looked = win_now_ms();
	HANDLE both[2] = { sound->ends, wants };
	if (SUCCEEDED(result))
		own_wake(NULL);
	while (SUCCEEDED(result)) {
		UINT32 waiting = 0;
		BYTE *room = NULL;
		result = IAudioClient_GetCurrentPadding(client, &waiting);
		if (SUCCEEDED(result) && size > waiting && SUCCEEDED(result = IAudioRenderClient_GetBuffer(render, size - waiting, &room))) {
			EnterCriticalSection(&sound->lock);
			fill(sound, (float *)room, size - waiting);
			bool tells = sound->wants_room && (sound->size - sound->count) * 100 >= (size_t)sound->rate;
			if (tells)
				sound->wants_room = false;
			LeaveCriticalSection(&sound->lock);
			result = IAudioRenderClient_ReleaseBuffer(render, size - waiting, 0);
			if (tells)
				own_wake(NULL);
		}
		if (SUCCEEDED(result) && !is_playing) {
			result = IAudioClient_Start(client);
			is_playing = SUCCEEDED(result);
		}
		UINT64 place = 0, at = 0;
		if (SUCCEEDED(result) && IAudioClock_GetPosition(clock, &place, &at) == S_OK && place) {
			EnterCriticalSection(&sound->lock);
			sound->heard = (unsigned long long)((double)place * sound->rate / (double)second), sound->heard_at = at;
			LeaveCriticalSection(&sound->lock);
		}
		if (SUCCEEDED(result) && win_now_ms() - looked > LOOK_MS) {
			looked = win_now_ms();
			IMMDevice *now;
			wchar_t *chosen = speaker(all, &now);
			if (chosen && wcscmp(chosen, id))
				result = AUDCLNT_E_DEVICE_INVALIDATED;
			CoTaskMemFree(chosen);
			if (now)
				IMMDevice_Release(now);
		}
		// Windows stops asking when the device goes away.
		if (SUCCEEDED(result) && WaitForMultipleObjects(2, both, FALSE, LOOK_MS) == WAIT_OBJECT_0)
			break;
	}
	if (is_playing)
		IAudioClient_Stop(client);
	if (clock)
		IAudioClock_Release(clock);
	if (render)
		IAudioRenderClient_Release(render);
	if (client)
		IAudioClient_Release(client);
	if (wants)
		CloseHandle(wants);
	return result;
}

static DWORD WINAPI run(void *with)
{
	win_sound *sound = with;
	SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_TIME_CRITICAL);
	HRESULT result = CoInitializeEx(NULL, COINIT_MULTITHREADED);
	if (SUCCEEDED(result)) {
		IMMDeviceEnumerator *all = NULL;
		IMMDevice *device = NULL;
		wchar_t *id = NULL;
		result = CoCreateInstance(&CLSID_MMDeviceEnumerator, NULL, CLSCTX_ALL, &IID_IMMDeviceEnumerator, (void **)&all);
		if (SUCCEEDED(result)) {
			id = speaker(all, &device);
			result = id ? play(sound, device, all, id) : HRESULT_FROM_WIN32(ERROR_NOT_FOUND);
		}
		CoTaskMemFree(id);
		if (device)
			IMMDevice_Release(device);
		if (all)
			IMMDeviceEnumerator_Release(all);
		CoUninitialize();
	}
	EnterCriticalSection(&sound->lock);
	sound->is_over = true;
	// win_message knows what Windows itself says. The rest are those of the sound service.
	sound->code = SUCCEEDED(result) ? ERROR_OPERATION_ABORTED : HRESULT_FACILITY(result) == FACILITY_WIN32 ? HRESULT_CODE(result) : result == AUDCLNT_E_DEVICE_INVALIDATED ? ERROR_DEV_NOT_EXIST
		: result == AUDCLNT_E_DEVICE_IN_USE ? ERROR_BUSY : ERROR_NOT_SUPPORTED;
	LeaveCriticalSection(&sound->lock);
	own_wake(NULL);
	let_go(sound);
	return 0;
}

GIVEN win_sound *win_sound_open(int channels, double delay_ms)
{
	if ((channels != 1 && channels != 2 && channels != 6 && channels != 8) || !(delay_ms > 0 && delay_ms <= 10000) || !own_get_port())
		return own_nothing(ERROR_INVALID_PARAMETER);
	win_sound *sound = calloc(1, sizeof *sound);
	if (!sound)
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	sound->users = 2, sound->channels = channels, sound->delay_ms = delay_ms, sound->is_resting = true;
	InitializeCriticalSection(&sound->lock);
	sound->ends = CreateEventW(NULL, TRUE, FALSE, NULL);
	HANDLE thread = sound->ends ? CreateThread(NULL, 0, run, sound, 0, NULL) : NULL;
	if (thread) {
		CloseHandle(thread);
		return sound;
	}
	sound->users = 1;
	let_go(sound);
	return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
}

GIVEN int win_sound_about(win_sound *sound, double *about)
{
	EnterCriticalSection(&sound->lock);
	DWORD code = sound->code;
	bool is_over = sound->is_over, is_open = sound->ring != NULL;
	double since = sound->heard_at ? (double)(long long)(now_100ns() - sound->heard_at) / 1e7 * sound->rate : 0, heard = (double)sound->heard + (since > 0 ? since : 0);
	// It can't have heard more than it was given.
	double left = (double)sound->real - heard;
	about[0] = sound->rate;
	about[1] = is_open ? (double)(sound->size - sound->count) : 0;
	about[2] = (double)sound->count + (left > 0 ? left : 0);
	about[3] = sound->heard_at != 0;
	about[4] = (double)sound->lost;
	sound->lost = 0;
	LeaveCriticalSection(&sound->lock);
	return is_over ? -(int)code : is_open ? 0 : WIN_NOT_YET;
}

GIVEN int win_sound_has_room(win_sound *sound)
{
	EnterCriticalSection(&sound->lock);
	bool has = sound->is_over || (sound->ring && ((sound->size - sound->count) * 100 >= (size_t)sound->rate || sound->count == 0));
	// Else it wakes whoever waits once there is.
	sound->wants_room = !has;
	LeaveCriticalSection(&sound->lock);
	return has;
}

GIVEN int win_sound_write(win_sound *sound, const float *samples, size_t count)
{
	size_t channels = (size_t)sound->channels, frames = count / channels, done = 0;
	EnterCriticalSection(&sound->lock);
	if (!sound->ring || sound->is_over)
		frames = 0;
	else if (frames > sound->size - sound->count)
		frames = sound->size - sound->count;
	while (done < frames) {
		size_t to = (sound->from + sound->count) % sound->size, part = sound->size - to;
		if (part > frames - done)
			part = frames - done;
		memcpy(sound->ring + to * channels, samples + done * channels, part * channels * sizeof *samples);
		sound->count += part, done += part;
	}
	if (frames)
		sound->is_resting = false;
	LeaveCriticalSection(&sound->lock);
	return (int)frames;
}

GIVEN int win_sound_rest(win_sound *sound)
{
	EnterCriticalSection(&sound->lock);
	sound->is_resting = true;
	LeaveCriticalSection(&sound->lock);
	return 0;
}

GIVEN void win_sound_close(win_sound *sound)
{
	SetEvent(sound->ends);
	let_go(sound);
}
