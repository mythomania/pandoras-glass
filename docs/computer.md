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
`tasks.find_missed` compares: the same for all impls. Where nobody keeps the runs, `list_runs` is nil, and it fails instead of saying that all is well. A `Service` that
dies and is started again all the time is "running" whenever one looks, so its state has `failures`.

## What only seems to be the same

- Notifications have two ends, and who has one needn't have the other: `Notifier` tells the person, `Notices` hears what programs want to tell.
- `Computer` can be turned off. `PowerSupply` is only looked at, and can be handed to anybody.
- What takes up the space on a disk is asked of a `Folder`, so it works for a server's too.
- Passwords: `Secrets` lists names. What is secret is told only by `read_secret` of one, in a field that no watcher is shown.
