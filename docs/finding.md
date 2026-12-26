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

What each has to know: a shelf has to come back to the thing later. How that goes is the matter of whoever knows the kind of thing, who hands in
two functions: `note(thing, told)`, a text to keep, and `find(note, told)`. No caller sees the text. `lua/marks/kinds.lua` has them for pages, games, mails, messages and files,
and `kinds.things` makes one shelf for all of these (`lua/marks/things.lua`).

A mailbox, a shelf, a collection of files, a notebook and a deck of cards are Findables by themselves. Games, people, events, tasks, entries of feeds, bookings and offers become one with `findable` of each
interface, which lists all and looks at each; a store is asked for the texts. There is no other way to search in any of them.

What a folder adds to that is names and places: it isn't needed to find anything.
