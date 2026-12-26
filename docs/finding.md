# Properties, and finding by them

A tag, a rating, when something was made, who is in it: whatever somebody wants to say about a thing. There is one form for that and one way to
ask for things by it, whether the thing is a file, a mail, a game or a person, and wherever the property is kept.

- **Property** (`lua/finding/property.lua`): a name and a text, a number, a time or a yes or no. Everything known about a thing is one, its title and its text as well. A thing has any number of them, also several with
  the same name, as with tags. Names are free: they are data, not a list that a program knows. A few that many things have are functions there,
  such as `property.tag("blue")`, so that nobody has to guess how others write them.
- **Condition**: which property, how it has to fit, and the value. These don't depend on each other: "contains this text" goes for every property that is a text,
  whether it's the title, a tag or a "mood" that somebody made up, and a condition without a name is about any of them. Of several, all have to hold; there is nothing beside them.
  `property.typed("invoice may")` makes conditions of what somebody typed, one for each word; whoever takes the typing calls it.
  `property.fits(properties, conditions)` is what they mean. Each impl that looks elsewhere has to mean the same, look at the rest itself or fail; it never leaves one out silently.
  Mail servers and stores are the exception, as nobody can fetch everything for each search: how they look for a text is theirs, and the interface says so.
- **A text that is large or far away** is a property, too, but an `UnreadText`: its name and a function that reads it. So listing the properties of a mail loads nothing, and a `Property` always has its value. It's read only
  if whether the thing fits depends on it, after everything at hand has been looked at. If it can't be read, that is a loss.
- **What is written in a file** is such a text, too. No collection knows how to read it, so whoever makes the Findable hands in who does, a `ReadText`: `documents.searching` makes one of readers of documents and of tables, and goes by
  the name, if the file has one there, or by how it begins. What nobody can read as a text, such as a picture, has no "text", and that is no loss; a broken document is one. `with_texts(findable, read_text)` of `lua/files/finding.lua` adds
  it to any collection of files, which still looks up the rest itself.
- **A folder** is searched by `finding.findable(tools, folder, read_text)` of `lua/folders/finding.lua`, with all folders in it. It tells entries and where they are. Their names are the property "title".
  Where in a file something is, `document.find` tells afterwards, in what `read_document` reads. That reads the file once more. Looking for a text with its capital letters goes only there.
- **Our own store** takes conditions in its queries (docs/store.md).
- **Findable(T)** (`lua/finding/finding.lua`): `find(conditions, told)` tells parts of `T`. Whatever holds things can have this function: a store of files that
  has no folders, a mailbox, a library of games. It doesn't say where the things are, as they may be in many such places or nowhere in particular.
  What couldn't be looked at, such as an event that can't be read, is in the `losses` of the part, whether or not it would have fit: nobody knows.
- **Search across everything** is a Findable itself, made of others by `finding.all`: its parts come as soon as one of them has something, and one that fails
  is told as an item, so it doesn't end the others.
- **Shelf(T)** (`lua/marks/mark.lua`): properties that are kept outside of the thing, for what can't hold them itself. A bookmark is a thing on a shelf, and
  a note or a tag is a property of it there. It's a Findable, too. `take_out` takes it off this shelf; the thing is still there. Deleting the thing
  is a function of the thing.

**Coming back to a thing** is there once. What holds things marks what tells each from the others (`results.Key`), and has `find_one(key, told)`, which tells the thing with that key, or nil: there is none now. On a disk, a server and in our store that is a
single step; where a source only gives everything, such as a feed or a statement of a bank, it goes through that. So nobody has a search of their own for it:

- **Addresses** (`lua/web/reaching.lua`): for "one of this list, by its key" the way calls `find_one` in place of the list.
- **Shelves:** a thing is marked with what it's in, so what a shelf keeps is the name of that and the key. `lua/marks/kinds.lua` has two functions for each kind: `note(thing)` and `find(note, told)`. No caller sees the text.
  Of a mail it's what other mails call it, as that stays when it's moved to another mailbox. `kinds.things` makes one shelf for pages, games, mails, messages and files (`lua/marks/things.lua`).
- **The index** below.

Some keys are only as good as the source: a line of a todo.txt and a booking without a number are known by what they say, and are others once that changes; a note in a folder is its place there. A message on IRC has none.

A mailbox, a shelf, a collection of files, a notebook and a deck of cards are Findables by themselves. Games, people, events, tasks, entries of feeds, bookings and offers become one with `findable` of each
interface, which lists all and looks at each; a store is asked for the texts. There is no other way to search in any of them.

What a folder adds to that is names and places: it isn't needed to find anything.

## Not going through everything

**Built: the index, `lua/finding/indexed.lua`, which conditions fit a thing, `lua/finding/conditions_by.lua`, and our own store, which files what its things say in the same way, `lua/finding/by_value.lua`.** "asymptotics. 'just' go through a list": what is asked often may only get slower with what it finds. There are two questions with the same conditions: which things fit these, and which conditions fit this thing.

### Which things fit: one index for whatever can't search by itself

`indexed.new({ filed, source, … }).findable` is a Findable of the same things. Whoever calls `find` sees no difference. There is one piece of code and one format, whatever the things are, and a file for each source: a notebook, a folder, a calendar. So giving up a source is
deleting its file, what is private stays with its source, and the time that a search takes says nothing about another one. `finding.all` asks each, which grows with the sources. What can search by itself, such as mail servers and our store, gets none.

**Filing.** Everything has a number in the file, and these are sorted, so that any of them is found without going through the others:

| | for |
|---|---|
| value, name, thing | "text is", with a name or without |
| name, number, thing; the same for times and yes or no | "from to", "from before", "is so" |
| name, thing | "has" |
| each different word, folded, and each of its endings | "text has": "voice" is how the ending "voice" of "invoice" begins. Words end at spaces and marks, and marks are filed, too |
| word, name, thing | where the words that were found are |
| thing: its properties, with its texts folded | the other conditions, also with several words after each other; and taking it out again |

Scripts without spaces have pairs of characters instead of words. So have words of more than 24 bytes, such as pictures written as text, as each would have all its endings. In those scripts a pair is about as rare as a word. In others "st" is in nearly every text, so a search for "store" goes through long lists.

**Finding.** The conditions that can lead are looked up a step at a time, all in turn. The first one whose list ends is the rarest, and leads. The others are checked with what is filed of each thing in that list, so nothing is read again. "any of" leads if each of
them can. "not" never leads. If the lists of the words together are longer than that of all things, as with a single letter, all things are gone through instead. Each thing that fits is then fetched, and if it has changed since, it's filed again and looked at again. So nothing is told that doesn't fit.

**Back to the thing.** What is filed is the way to it: the `results.Key` of each step, as in the addresses of `lua/web/carried.lua`. It's a way inside of the source, so it gives no right that the source doesn't.
- Each step is a `find_one`, above.

**A source** (`lua/finding/sources.lua`) is what the index gets things from: what has changed, those with these keys, what is known of one, and to hear of changes. It isn't in the interfaces. `folders.finding.source`, `notebook.source`, `calendar.source`, `task.source`, `people.source` and those of games,
feeds, accounts and sessions give one. Whoever has a thing gets no more by it than the thing gives. `sys.open_index(path)` gives the file.

**Following.** A source says for each thing what tells whether it's another one now, without reading it: size and time of a file, `ETag`, the version of a note, the key of a mail. How the text was read counts, too, so a better reader reads again.
- While it's followed, only what changed is filed. `follow_changes` of a folder is about that folder alone, so it takes one for each folder.
- After a new start, or after a gap, all is listed once and compared, and only what is another one is read. What isn't there any more is only taken out after a complete list.
- Calendars, people, tasks and notebooks tell what was changed. The first three ask only for what is another one since the last time (`list_changes` of `lua/cards/card.lua`, `lua/finding/changes.lua`). Mailboxes and feeds only tell what is new, not what is gone. Games, bookings and sessions tell nothing, so they are listed again now and then.

**Before it's filled,** `find` tells what is filed that fits, and in the losses one line for each source: how many things weren't looked at yet, or that nobody knows how many. The same goes for texts that aren't read yet, as names and other small things are filed first, then the
texts. It goes on after a new start where it was. It works in pieces and in another process, as our store's helper does, so nothing waits for it.

**What may be missing** has a time. Where nothing says what changes, such as a feed, an account or a folder on a server, the source is only asked every 15 minutes, a calendar more often. So each search there has a loss with `since_unix_seconds`: what is new or was changed since then may not be found. It's the same
after a start until everything was compared, and while a server is away. `look_again` is what "Reload" does: it asks at once.

**Is it the one of our store?** The filing is (`lua/finding/by_value.lua`), in the store's own file. The rest isn't: `lua/things/kept.lua` keeps who said what and how it was before, which for things of others would be a second past, and `lua/things/found.lua` has sorted lists that stay right after a change.

### Which conditions fit: the other direction

`fitting = conditions_by.new()`, then `fitting.add(conditions, what)`, which gives a function that takes it out again, and `fitting.of(properties, unread)` -> all `what` whose conditions hold, in no order. It's for how something is shown, what makes a sound, what is told to the user, and what runs
by itself. What several that fit mean together is up to whoever asks. Something that happened has properties like any thing.

- **Each set is filed under one of its conditions,** the one that the fewest others are filed under. If too many gather in one place, those that can go elsewhere do. "any of" is filed under each of its parts.
- **Exact values** are looked up, by name and value, or by value alone. **Numbers and times** are in a sorted tree of ranges, which gives those around a number.
- **Texts** that have to be contained are filed under a piece of 8 bytes, or of 4 or less if they are shorter: that piece of them that the fewest others are under. Of a thing's text each piece is looked up, so it's gone through once, or a few times if there are short ones. The first plan was one tree of all
  texts ([Aho and Corasick, 1975](https://doi.org/10.1145/360825.360855)), which has to be built again now and then as more come.
- What is found this way is checked with `property.fits`. An `UnreadText` isn't known, so a condition that depends on it doesn't fit, also within "not". Nothing is read, and the answer is there at once.

It's in memory. Whoever keeps the conditions, such as our store, hands them over at each start.

### How it grows

*Rarest*: how many things the rarest condition fits, or how many sets are filed where this thing leads.

| | grows with | not with |
|---|---|---|
| finding things | the rarest of the conditions, times how many there are; and the different words that contain the text | all things |
| finding one after a change | what was changed | all things |
| filing a change | the size of that thing | all things, other than one more level of a sorted tree now and then |
| which conditions fit | the size of the thing, and the rarest | all conditions |
| adding or taking out a set | its size, and a little with the logarithm of all | all conditions |

**What does grow with everything, and why:**
- **The first filling** reads everything once, and texts are most of that. Nothing else can know what is in them.
- **A disk after a new start:** each file has to be asked for its size and times (`version` of a File: also when a tag was changed), as Linux doesn't say what was changed while nobody listened. No content is read. CalDAV and CardDAV tell only what changed (sync tokens, else the ETags of all); IMAP can too (`MODSEQ`), but ours doesn't ask for that yet.
- **Listening to a disk** takes one watch for each folder, and the system has a limit for these. Folders beyond that are listed again now and then.
- **Two common conditions that hardly anything fits together:** the rarer of the two is gone through. To avoid that, each pair of conditions would need a list of its own.
- **Only "not", or nothing at all** goes through everything, and mostly finds nearly everything. Sets of conditions like that are checked for each thing.
- **Conditions at a start:** all are filed once, as they have to be read then anyway.
- **One letter** is in most words, and finds most things. The first of them come at once.
- **A notebook** still reads all its notes when it's opened, as links are only known once all are. While somebody follows it, which the index does, only the notes that were changed are read again, in files and in our own store. Then the table of what there is gets copied, which grows with the number of notes, but reads none of them. If a name or a day is another one, all links are looked at again, as they can lead elsewhere. Notion and Joplin don't say here which note was changed, so theirs are listed again, and those with a new version read.
- **A log in files** is read backwards from its end, page after page, so a search for something rare or long ago reads all that is newer. Lines are mostly in the order of time, so a time could be found by halving; that isn't built.
- **TMSU** is asked by the first condition that names a tag or a property. If only words are given, the tags of all files that have some are read.
- **A file of marks** is read again only if it's another one. Finding in it goes through all marks in memory.
- **A feed** can only be asked for all, so finding in it asks once for each part of what is found.

**On disk:** 1.7 times the texts, with 742 files of our own code and docs. The folded texts are most of it, as they are kept whole to check what stands next to each other. As numbers of words, which was the first plan, it would be about as large as the texts, estimated, but slower to check. In Chinese or Japanese it's
more, not measured. So beside photos and films it's nothing, beside a notebook about another notebook. It can always be made again, so
it's in the cache directory and in no backup.

**Private:** whoever has the file can read nearly all of the texts, as the words are in it in their order. So only its user may read it, it's as private as the things themselves, and a log says nothing of what is in it. What is deleted is overwritten in it (`secure_delete` of SQLite, and that of its index of words),
at once when the program itself deletes something (`take_out`), else once the index hears of it. What is on an encrypted or removable disk, or needs a password, isn't filed elsewhere unless the user wants it: without having been told that they do,
`indexed.new` gives no index for such a place, nor for one of which nobody knows. `sys.place_of` says what a folder is on, for the kept looks of `media.md` as well, and a person can say that a disk stays (`sys.staying`). If a whole disk is encrypted and the index is on it as well, nothing leaves it. Passwords are never filed.
If the person takes back that a disk stays here or that they want an index, whoever opened it calls `give_up`, which deletes the file. So that has to be kept with the index: which disk it's for.
Where the program has a list of the disks that stay here, whoever opens an index gives it to `place_of` as well, and listens to it: a disk that is taken back is when `give_up` is due.

**Up to the user:** which places are filed with the texts of their files. Until they say, only those that they have opened as a source (`read_text_if` in `lua/folders/finding.lua`).
