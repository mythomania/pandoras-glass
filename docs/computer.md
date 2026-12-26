# The computer itself, as interfaces

Settings, screens, sound, networks, devices, what runs, what is installed, power, disks and logs. How interfaces are made here in general is in
`docs/interfaces.md`; what each promises is in its file. This says why there are these and no others.

## What they share, and what they don't

**A plan** (`lua/plans/plan.lua`). What is hard to take back is shown first and then done: `{ changes, losses, unknowns, download_bytes, carry_out }`. Three
things that seem to have little in common come down to it: making a declared state real (NixOS, OpenTofu, Ansible), installing programs and going back, and
dividing a disk. Going back is a plan like any other. `unknowns` says what nobody can know before, as with a script that Ansible runs. If things aren't as they
were when the plan was made, `carry_out` fails and nothing is done. So NixOS is one impl of `Declared` beside others.

**"Connect" isn't one thing.** Wi-Fi, Bluetooth, USB sticks, printers, screens and sound outputs were compared by what has to be asked, what one has afterwards and how it ends:

| | What it takes | What there is afterwards | So it is |
|---|---|---|---|
| Wi-Fi, VPN | maybe a password | a way to others, for all programs; one Wi-Fi at a time | `Network` |
| Bluetooth | that both agree on a code, once | whatever the device is: it turns up as a sound output, a battery | `NearbyDevice` |
| USB stick | nothing: it's plugged in | a Folder, which has to be closed before it's pulled out | `Disk` |
| printer | nothing, or finding it | somewhere to print | `Printer` |
| screen | nothing | a place in an arrangement with all the others | `Screens` |
| sound output | nothing | where sound goes | `SoundDevice` |

What would be left for all is a name and "is it connected". No code could do anything with that, so there is no such interface.

**A thing can turn up in several of them**, and none knows of the others: headphones are a `NearbyDevice` and a `SoundDevice`.

**A screen's light is apart from its arrangement**: the one is done by the kernel or over the monitor's cable, the other by what draws the desktop, and whoever may
dim a screen needn't be able to turn others off. `plug_name` says which belong together.

**Pausing is three things**, and each is where it belongs. A `RunningProgram` is paused without knowing it: possible for all that runs on this computer, as the kernel can do that to any process, and
for containers and virtual machines. It is not possible for what runs elsewhere, and whoever talks to a paused program may give up. A `Player` pauses the music and goes on running. A `Task` is
held: what runs ends as always, and no other begins.

## Settings

What is stored, what is in effect and what is declared are three things. `Setting.find_state` tells the first two: `places` has what is stored, the
strongest first, and `in_effect` what the program goes by. `waits_for` says why they differ. The third is `Declared`: it's about more than settings, and
making it real is a plan, not a change of one value.

A setting whose kind isn't known until the program runs can't have a type, so `Value` says what it is. Code that knows its setting asks once, with
`settings.as_number(setting)`, and has types from there on.

## Runs that nobody noticed

Whether a run was missed can't be asked of any program, as it's what is not there. So a `Task` tells what was due and what ran, and
`tasks.find_missed` compares: the same for all impls. A `Service` that dies and is started again all the time is "running" whenever one looks, so its state has `failures`.

What nobody can tell must not look like "all is well". So neither tells a mere list, which would be empty then: what they tell has an `is`, and the type checker wants each one handled.

- `tasks.find_failures`: "went well", "failed" with the runs in between of which nobody knows beside the failures, or "unknown". That it never ran is "unknown", too.
- `tasks.find_missed`: "none missed" with how often it was due, "missed", or "unknown" for times before anybody kept the runs. `list_runs` says since when they are kept.
- `failures` of a `Service`: "counted", or "nobody counts", as with runit.
- Where nobody keeps the runs, or whoever asks may not read them, both fail.

cron never says how a run ended: each is "unknown". Its mail doesn't say it either, and silence there means only that nothing was printed. A line whose command begins with
`trap 'logger -t cron-ended "$$ $?"' EXIT;` writes its exit code into the log of cron, and then failures are found (`lua/schedules/cron_tasks.lua`). A person can choose that for a task:
`noting_ends.plan_change` shows the line as it is and as it will be, and only carrying out that Plan writes it, and it can be taken out the same way. It's there if the crontab can be written, cron's log can be read and the shell knows such a trap.
The runs from before are still found, as the log is searched for the line with it and without it. Whether cron finds `logger` nobody can say before; systemd notes all this by itself, so its tasks have no `noting_ends`.

## Sound

Four ways lead to a loudspeaker here: ALSA (the kernel itself), JACK, PipeWire's own way and PulseAudio's protocol. What they have was compared by what somebody wants from them:

| | ALSA, no server | JACK | PipeWire | PulseAudio's protocol |
|---|---|---|---|---|
| several programs at once | no: whoever has the device has it alone | yes | yes | yes |
| several sounds of one program, of any rate | no | no | one stream for each | one stream for each |
| volumes | the card's own controls, if it has any | none | yes | yes |
| who chooses the delay and the rate | whoever opens it | the server, for all | asked for, and the server decides | asked for, and the server decides |
| connecting anything with anything | no | yes | yes | no: only moving a sound to a device |
| can go away and come back | a card that is pulled out | the server | the server | the server |

So these are four interfaces, and nobody has to know which way is behind them:

- **`SoundOutput`** plays sounds: several at once, each of its own rate, from any place. It is what `lua/sound/output.lua` has promised all along and what the film player is handed; that file
  is the impl for PulseAudio's protocol. Time goes on without a server, and a sound is heard again from the place where it is by then.
- **`SoundLine`** is one stream of samples with a fixed rate, to a device or from it. ALSA, JACK and PipeWire give that. `mixed_output(line)` makes a `SoundOutput` of any of them: it adds
  up the sounds and converts their rates. So that is written once, and none of the three impls knows of sounds, places or volumes. PulseAudio needs no mixer of ours.
- **`SoundDevices`** is what there is and how loud, as before. JACK has no volumes and an ALSA card may have none, so a device has `levels` or nil, instead of functions that always fail.
- **`Connections`** is what gives something, what takes it, and which are connected. JACK's ports and PipeWire's links are the same thing here. MIDI goes the same way in both, so a port has a
  `kind`, "sound" or "midi", and only two of the same kind can be connected. ALSA and PulseAudio have nothing like it, so they don't have the interface.

**What only some have** is on the line that has it, and nil otherwise: `choose_delay`, `follow_missed` for deadlines that were missed. Being the only one to use a device is not a wish but what a way does: ALSA's lines
have `is_alone = true`, and opening one that is in use is "not now". The rate is told, not chosen, since only ALSA's belongs to the program.

**Missed deadlines are told, not hidden.** A line goes on by itself after one. How many samples were lost is told if the way knows it.

**A server that goes away** ends the line with a trouble. Coming back is not the line's matter: `mixed_output` opens another one, once a second, and time goes on meanwhile, as with PulseAudio. A recording has a gap then and says
how long it was, as samples that nobody heard can't be made up.

**Samples never wait for Lua.** A line has what is to be played some time ahead, as `docs/media.md` found that no pause of LuaJIT may be near a deadline. JACK calls from a thread that may not wait, so nothing of ours runs
there: that thread only copies from a memory that both have.

**Recording** is a line in the other direction. Whoever is handed one can listen in the room, and whoever isn't, can't. Whether the person is asked each time is open.

## What only seems to be the same

- Notifications have two ends, and who has one needn't have the other: `Notifier` tells the person, `Notices` hears what programs want to tell.
- `Computer` can be turned off. `PowerSupply` is only looked at, and can be handed to anybody.
- What takes up the space on a disk is asked of a `Folder`, so it works for a server's too.
- Passwords: `Secrets` lists names. What is secret is told only by `read_secret` of one, in a field that no watcher is shown.

## What the impls showed

- **Screens.** Two desktops know in different ways whether somebody else has rearranged the screens: wlroots by a number that changes each time, Mutter by one that only
  changes with the screens that there are. The interface promises it, so Mutter's impl compares the arrangement itself. Mutter wants a main screen, which no other
  desktop has; it stays the one it is and isn't in the interface. That a screen is asleep is a
  state of its own, beside where it is shown. Mutter has one for all screens, so putting them to sleep is for all. wlroots gives the power of a screen to one program at a time, so
  following the screens leaves that out: it would keep the user's own tool from turning them off.
- **Sound.** A volume is one number. That one side is louder than the other is kept, but can't be asked or changed. WirePlumber's own program makes both sides
  the same when it sets a volume, so the impl sets each channel.
- **A screen's light.** `ddcutil` speaks to three or more monitors at the same time when it looks for them, which can crash a graphics card. So what is on a cable is
  read from the kernel, and one monitor after the other is spoken to. Listing speaks to none, so whether a monitor listens, or has a contrast, only shows when it's asked.
- **Wi-Fi with accounts.** Whoever calls an access point the same as somebody else's is sent the password, unless a certificate says whose it is. So these are only joined with a profile that
  somebody made with one.
- **Connecting sound.** JACK numbers its ports anew after a restart, and PipeWire gives numbers away again, so each port is known by more than its number and looked up before a change.
- **Notifications.** On a desktop, the program that shows them says what became of each. A push service only says that it has passed it on, so a reaction can be
  "handed on", with a way to take it back. That something was seen on another device is told only by such a service.
- **Secrets.** Notes about a secret are asked for one by one, as KeePass's program needs a run for each; a list has only names.
