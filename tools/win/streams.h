// A stream for our end of a pipe, whose handle it takes and closes; it has to be made with FILE_FLAG_OVERLAPPED.
win_stream *own_pipe(HANDLE handle, bool can_read);
