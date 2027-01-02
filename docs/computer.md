# System interfaces

Interfaces for the computer itself: settings, screens, sound, networks, devices, processes, services, scheduled tasks, installed programs, power, disks and logs. General rules are in interfaces.md, and each
interface is documented in its own file. This document explains the design decisions that span several of them.

## Structure

**Plans** (`lua/change_plans/change_plan.lua`). Operations that are hard to undo return a plan first: `{ changes, losses, unknowns, download_bytes, carry_out }`. This covers applying a declared state (NixOS, OpenTofu, Ansible), installing
programs, rolling back, and partitioning disks. `unknowns` lists what can't be predicted, such as the effect of a script. `carry_out` fails without doing anything if the state has changed since the plan was made.

**No common "connect" interface.** Networks, Bluetooth devices, USB sticks, printers, screens and sound outputs differ in what connecting needs, provides and how it ends. A shared interface would only have a name and "is connected". One device can appear in several interfaces: headphones are a `NearbyDevice` and a `SoundDevice`.

**Separate capabilities.** What shouldn't be granted together is separate:

- `BrightnessControls` and `ScreenManager` (arrangement). `plug_name` links the two.
- `PowerSupply` (read-only) and `Computer` (can shut down).
- `Notifier` (show notifications) and `NotificationSource` (receive those of others, such as other programs or whoever sends to the phone).
- `Secrets` lists only names. Only `read_secret` returns a secret, and it's never logged.

**Three kinds of pausing.** A `RunningProgram` is suspended without its cooperation, which also works for containers and virtual machines, but others waiting for it may time out. A `Player` pauses playback. A `Task` is held: the current run finishes, and no new one starts.

**Settings.** The stored, effective and declared values are different things. `Setting.find_state` returns the stored values by precedence (`places`) and the effective one (`in_effect`); `waits_for` says why they differ. Declared state belongs to
`Declared`, because applying it is a plan. A setting's type is only known at run time; `settings.as_number(setting)` and similar functions check it once and return a typed setting.

## Scheduled tasks and services

"Unknown" must never look like "everything is fine", so these functions return tagged results instead of lists that could be empty for either reason:

- `tasks.find_failures`: "went well", "failed" or "unknown". A task that never ran is "unknown".
- `tasks.find_missed` compares the due times with the actual runs: "none missed", "missed" or "unknown" for the time before runs were recorded.
- `failures` of a `Service` counts restarts, because a service in a crash loop looks "running". It's "nobody counts" with runit.

cron logs that a run started, but not its exit code. `noting_ends` offers a plan that adds `trap 'logger -t cron-ended "$$ $?"' EXIT;` to a crontab line, so that failures can be found. It's reversible, and only available
if the crontab is writable, cron's log is readable and the shell supports the trap. systemd records exit codes itself.

## Sound

| | ALSA without a server | JACK | PipeWire | PulseAudio protocol |
|---|---|---|---|---|
| several programs at once | only if the card supports it | yes | yes | yes |
| volume | the card's controls, if any | none | yes | yes |
| latency and sample rate chosen by | the program | the server | the server, on request | the server, on request |
| free routing | no | yes | yes | no, only moving a stream to another device |

There are five interfaces, independent of the backend:

- **`SoundOutput`** plays several sounds, each with its own sample rate. `lua/audio_io/pulse_sound_output.lua` implements it for the PulseAudio protocol. Playback time continues without a server, so video keeps running.
- **`PlaybackDevice`** and **`CaptureDevice`** (`lua/audio_io/pcm_stream.lua`) open a stream with a fixed sample rate: ALSA (`alsa_card_streams.lua`), JACK (`jack_alsa_plugin_streams.lua`) and PipeWire (`pipewire_alsa_plugin_streams.lua`). `mixed_sound_output.lua` turns a `PlaybackDevice` into a `SoundOutput` by mixing and resampling. All three use ALSA's library in a separate process (`lua/library_process/alsa.lua`), so no Lua runs in real-time threads.
- **`SoundDevices`** lists devices, volumes, and the streams of programs that play and record. `volume_control` is `nil` where software can't change the volume.
- **`PortConnections`** are the ports of JACK and PipeWire and the connections between them, for audio and MIDI.
- **`SoundGraph`** (`lua/audio_io/sound_graph.lua`) is the same without ports, for showing and changing who hears whom: things that give or take sound (a program's stream, a device, a device's monitor), one line between two of them, `connect`, `disconnect`, and `create_level_meter`. It can be carried to a window or a page as it is. `lua/audio_io/pipewire_sound_graph.lua` implements it in PipeWire's own protocol (`pipewire_protocol.lua`, `spa_pod.lua`: the registry, each node's description, links by `link-factory`, removal through the registry), without a library or the `pw-*` tools; `linux.system` hands it out as `sys.sound_graph`. A line is all links between two nodes: channels of the same position are linked, and a single channel with all of the other side. What the session manager linked is `created_by = "system"`. Levels are `lua/audio_io/pulse_peak_meters.lua`: one peak-detect recording stream per thing through the PulseAudio protocol (25 values a second), which PipeWire's own protocol can't give without shared memory and a realtime thread. Measured in a box with a null sink: four meters cost the server's two processes about 0.75% of a core together. Tried against PipeWire 1.6.11 with WirePlumber 0.5.18 only.

Behavior:

- Features of only some backends are optional fields, such as `set_delay` (only ALSA). `has_exclusive_access` says that no other program can use the device; opening a busy one returns "not now".
- Underruns and overruns are reported, with the number of lost samples if known.
- A stream ends when its server or device goes away. `mixed_sound_output.lua` opens a new one, retrying once a second.
- **Latency.** Feedback for a key or click should be heard 20 to 70 ms after the touch ([Kaaresoja 2016](https://theses.gla.ac.uk/7075)); we aim for at most 50 ms of output latency. `set_kept_ready` keeps the device open, and `estimate_latency_ms()` returns the expected latency, or `nil` if it's unknown (`is_delay_complete()`).
  An idle mixer keeps no samples queued, so the first sound starts immediately. A sound that starts during playback waits for the queued audio (about 100 ms), except with PulseAudio, which has one stream per sound.
- **Recording** requires a `CaptureDevice`, so there is no permission prompt. `list_capture_streams` shows who is recording and whether from a microphone, and `stop` ends it where possible. Recordings that a backend can't see are reported as a loss, so an empty list isn't mistaken for "nobody":
  programs that access the card directly (PulseAudio, PipeWire), or that record through a server (ALSA). With JACK, use `PortConnections`.

## Implementation notes

- **Screens:** `arrange` returns "not now" if someone changed the layout meanwhile. wlroots has a serial number for that; for Mutter, the implementation compares the layout itself. Mutter needs a primary screen, which isn't in the interface: the current one is kept.
  Sleep applies to all screens at once. wlroots gives control of a screen's power to one client at a time, so `follow` leaves power out to avoid locking out the user's own tool.
- **Brightness:** `ddcutil` queries three or more monitors in parallel during detection, which can crash a graphics card. So we list monitors through the kernel and address one at a time. Whether a monitor supports DDC/CI only shows when it's used.
- **Volume** is a single number. Changing it keeps the balance between the channels, unlike WirePlumber's `wpctl`.
- **Wi-Fi with user accounts (802.1X):** without a certificate check, a fake access point would receive the password. So we only join these networks with an existing profile.
- **Ports of JACK and PipeWire** get new numbers after a restart, so they're looked up by more than their number before a change.
- **Notifications:** a desktop reports what happened to a notification. A push service only confirms that it was sent, so such a `ShownNotification` has no `await_notification_response`.
- **Secrets:** notes are read one at a time, because KeePass's command-line program needs one run per entry.
