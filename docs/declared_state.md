# Declared state

A person declares how their computers should be: settings, installed software, services, fonts. The app keeps that in git and makes each computer match it. This generalizes `~/git/rhizone/settings`, which does it for settings. The user on undo: "just declaratively keep track of everything. that's what rhizone/settings is for /hj", and "think of it as a generalization of `settings`".

A target is something that has a state, such as a configuration file or a package manager. It can read its state, plan a change and apply exactly that plan. It doesn't know what is declared. Everything else is one engine for all targets:

- It merges each target with the declared state, against the state that both last agreed on, as `settings` does. So it never removes something only because it isn't declared.
- Undo reverts one change in the declared state and applies the difference. Later changes stay.
- It stores the versions of each computer with each change, so that an update can be undone.
- A change from another computer is applied without asking only if its preview has nothing but requested effects that can be undone. Removing software always asks.

The engine and configuration files as its first target are built. No screen uses them, so nothing creates them in `lua/pdog/startup/` yet.

| In `lua/declared_state/` | |
|---|---|
| `declared_state_target.lua` | interface: a target |
| `declared_state_engine.lua` | interface: what screens use. Plans changes, lists them, undoes them |
| `versioned_text_files.lua` | interface: text files that are saved together as versions, and exchanged with other computers |
| `merging_declared_state_engine.lua` | the engine. It knows only the interfaces |
| `target_entry_decision.lua` | what happens to one entry |
| `declaration_layers.lua`, `declaration_version_merge.lua`, `declared_entry_document.lua` | the files that say what is declared, and merging two versions of them |
| `git_versioned_text_files.lua` | the files in git |
| `configuration_file_target.lua`, `data_file_entries.lua` | configuration files: the target, and single entries of a data file. It can only reach its own file, through `lua/files/replaceable_text_file.lua` |

## What is declared

A git repository that all computers of the person share:

```
layers.toml                     [everywhere]
                                priority = 0
                                [laptop]
                                priority = 1
                                computers = ["laptop"]
layers/<layer>/<target>.toml    [entries]
                                theme = "dark"
                                [absent]
                                font = true
```

- **An entry is in one of three states:** it has a value, it is absent, or nothing is declared about it. Only the first two change a target.
- **The layer with the highest priority decides,** among those that apply to the computer. Without `computers`, a layer applies to all.
- **If the list of layers can't be read, or a file belongs to no layer, nothing is planned.** Otherwise a typing mistake would look like everything had been withdrawn. An entry that can't be read only blocks itself.
- **The repository has no working tree.** One would be out of date after each change, and committing it by hand would revert that change. Who wants to edit by hand clones it and pushes.

A second repository belongs to one computer and is never sent anywhere. It has the state that both sides last agreed on, what the target had before an entry was first declared, and what each change did to each target. These can be values that the person never declared.

## Deciding about an entry

| Declared | Target | |
|---|---|---|
| as agreed | changed | The layer that decides gets the target's state. |
| changed | as agreed | The target gets the declared state. |
| both the same | | They agree from now on. |
| changed | changed | Conflict. Both stay until the person decides. |
| a value, never agreed | nothing | The target gets the value. |
| anything else, never agreed | different | Conflict. |
| withdrawn | as agreed | The target gets back what it had before the entry was declared. |
| withdrawn | changed | The target keeps it. |
| nothing | anything | It stays, and is only listed. |
| anything | unknown | Nothing happens, and the reason is listed. |

An entry is also left alone if one side has a value where the other has a table. When the person requests something, they have seen the target's state, so it counts as agreed. That's how conflicts are decided.

## Changes

Every operation returns a plan with a preview. Applying it checks that neither the declarations, nor this computer's records, nor any target that it changes are different from what the preview was made from. Otherwise it does nothing. It then saves in this order:

1. the declarations, as one commit
2. in this computer's repository: the state that the change starts from, and that the change is unfinished
3. each target. If one fails, the others are still applied
4. in this computer's repository: the new agreed state, and what the change did

After a crash, the next plan finishes the record from what the targets have, and synchronizing proposes what is missing. Only a crash between 1 and 2 is different: nothing says then that the person saw the target's state, so where the target had changed too, they are asked again.

**Undoing** merges the version before the change into the present one, with the version after it as the common one. An entry that was changed again later stays and is listed. The target gets back what it had before the change if it still has what the change wrote. So undoing the decision of a conflict opens the conflict again. A layer stays as long as something is declared in it. Undoing is a change like any other, so it can be undone. Versions, such as those of packages, can only be restored on the computer where they changed. The merge of two computers can't be undone as a whole, only the changes in it.

**Merging with another computer** compares entry by entry with every newest common version. A commit is only made once all conflicts are decided. Until then, the changes of the other computer that don't conflict wait too.

## Configuration files

- Only the text of the changed entry is edited. The result is read again, and the change is refused if it says anything else than what was requested.
- The new content is written to a temporary file next to the old one, and both exchange their names in one step. If the replaced content then isn't what was expected, because a program wrote at that moment, the names are exchanged back. So the file is whole at every moment.
- File systems that can't exchange names, such as NFS, get an ordinary replacement directly after a last check. What a program writes in between is lost there.
- A symbolic link stays one. Permissions and the extended attributes that programs set are kept, access control lists aren't. Read-only files and files with several hard links are refused.
- If the program is known to overwrite its file while it runs, nothing is written until it has ended. If it's unknown whether it runs, it counts as running.
- These can't be declared, so they are listed as unknown and never changed: null, a name that occurs several times (`ExecStart` in systemd, `bind` in Hyprland), and anything that follows a syntax error.
- A list is one value, so two changes of the same list conflict.
- If one entry can't be changed, the other changes to that file wait too, as a plan is applied completely or not at all.
- A crash between exchanging the names and deleting the old file leaves a hidden file named `.NAME.1.pdog-new`. It isn't deleted later, as it could have the only copy of something.
- Undoing the creation of a file leaves it empty.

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

- Which program overwrites its file, and how to find out whether it runs. The target is told both.
- This computer's records grow with each change and are never thinned out.
- How the engine orders changes in several targets that need each other, such as a theme and its font.
- Which package is the same program on another system ([software.md](software.md), "Matching packages across sources").
