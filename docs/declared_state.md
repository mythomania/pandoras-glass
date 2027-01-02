# Declared state

A person declares how their computers should be: settings, installed software, services, fonts. The app keeps that in git and makes each computer match it. This generalizes `~/git/rhizone/settings`, which does it for settings. The user on undo: "just declaratively keep track of everything. that's what rhizone/settings is for /hj", and "think of it as a generalization of `settings`".

Only the interface exists so far: `lua/declared_state/declared_state_target.lua`. A target is something that has a state, such as a configuration file or a package manager. It can read its state, plan a change and apply exactly that plan. It doesn't know what is declared. Everything else is one engine for all targets:

- It merges each target with the declared state, against the state that both last agreed on, as `settings` does. So it never removes something only because it isn't declared.
- Undo reverts one change in the declared state and applies the difference. Later changes stay.
- It stores the versions of each computer with each change, so that an update can be undone.
- A change from another computer is applied without asking only if its preview has nothing but requested effects that can be undone. Removing software always asks.

Documents, actions such as sending a message, and live values such as processor usage aren't declared state. Neither is the data of programs: going back to an older version doesn't convert it back.

## Checked against four targets

On paper, with the facts in [software.md](software.md), many of which are from memory. Nothing was tried.

| | Configuration file | apt | NixOS configuration | winget |
|---|---|---|---|---|
| Entry | a key | a package that somebody asked for | an option, or one element of a merged list | an installed program |
| Planning | compares the text | simulates | edits a copy and builds it, which takes minutes | can't simulate |
| Preview | the edit | all packages with versions and sizes | the edit, and the difference between both systems | only what was requested; the rest is an unknown effect |
| Applying | the program may have to restart, or to end first | needs administrator rights | needs administrator rights | the installer may ask for them |
| Undoing | the earlier value | the earlier versions, while they can be downloaded | the earlier text and `flake.lock` | the earlier version, if the installer allows it |

What this changed in the interface:

- **Entries and versions are planned together.** Otherwise undoing would rebuild a NixOS system twice, with a state in between that nobody wanted.
- **Each element of a merged list is an entry,** as each can come from another file of a NixOS configuration.
- **Planning reports progress and can be canceled,** not only applying.
- **A target can say that it doesn't know who chose an entry.** winget doesn't tell dependencies apart, so they aren't declared without asking.
- **Licenses are part of the preview.** Applying fails if one wasn't accepted.

## Open

- How the engine orders changes in several targets that need each other, such as a theme and its font.
- Which package is the same program on another system ([software.md](software.md), "Matching packages across sources").
