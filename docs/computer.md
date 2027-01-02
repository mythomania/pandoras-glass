# System interfaces

Design decisions for the interfaces to the computer itself: settings, screens, sound, networks, devices, processes, services, scheduled tasks,
installed programs, power, disks and logs. The general rules are in interfaces.md.

## Across interfaces

- **Operations that are hard to undo return a plan first** (`lua/change_plans/change_plan.lua`): what changes, what is lost, what can't be
  predicted, and a function that makes exactly these changes or fails if the state has changed since.
- **There is no common "connect" interface.** Networks, Bluetooth devices, USB sticks, printers, screens and sound outputs differ in what
  connecting needs, provides and how it ends. A shared interface would only have a name and "is connected". One device can appear in several
  interfaces: headphones are a Bluetooth device and a sound device.
- **What shouldn't be granted together is separate:** brightness and screen arrangement, reading the battery and shutting down, showing
  notifications and receiving others', listing secrets and reading one.
- **Three kinds of pausing differ.** A running program is suspended without its cooperation, which also works for containers and virtual
  machines, but whoever waits for it may time out. A media player pauses playback. A scheduled task is held: the current run finishes and no new
  one starts.
- **A setting's** stored, effective and declared values are different things. Declared state (`declarative_configuration.declared`) is applied
  through a plan.
- **"Unknown" must never look like "all is well".** Task failures, missed runs and service crash counts are tagged results, not lists that could
  be empty for either reason.

## Sound

| | ALSA without a server | JACK | PipeWire | PulseAudio protocol |
|---|---|---|---|---|
| several programs at once | only if the card supports it | yes | yes | yes |
| volume | the card's controls, if any | none | yes | yes |
| latency and sample rate chosen by | the program | the server | the server, on request | the server, on request |
| free routing | no | yes | yes | no, a stream can only move to another device |

All in `lua/audio_io/`:

| Interface | For | Implemented with |
|---|---|---|
| `SoundOutput` | playing several sounds, each with its own sample rate | PulseAudio protocol, or `mixed_sound_output.lua` over a `PlaybackDevice` |
| `PlaybackDevice`, `CaptureDevice` | one stream with a fixed sample rate | ALSA library, also for JACK and PipeWire through their ALSA plugins |
| `SoundDevices` | devices, volumes, which programs play and record | `pactl`, WirePlumber, ALSA |
| `PortConnections` | ports of JACK and PipeWire and their connections, audio and MIDI | JACK over D-Bus, PipeWire's tools |
| `SoundGraph` | who hears whom, without ports | PipeWire's own protocol, no library |

- The ALSA library runs in a separate process, so no Lua runs in real-time threads.
- Recording needs a `CaptureDevice` capability, so there is no permission prompt.
- A sound that starts while another plays waits for the queued audio (about 100 ms), except with PulseAudio, which has a stream per sound.
- `SoundGraph` takes levels through the PulseAudio protocol, because PipeWire's own protocol can't provide them without shared memory and a
  real-time thread. Four meters cost the server's two processes about 0.75% of one core (measured with a null sink).
- `SoundGraph` was only tried against PipeWire 1.6.11 with WirePlumber 0.5.18.
