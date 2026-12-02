# 01 — The base {#base}

<!-- surfex: class orientation -->

What every Macaw package shares. Each package brings its own types, keys, migration steps and wording, and the base supplies what they have in common. The modules came from `macaw_layers`' document kernel ([macaw_layers 01](https://github.com/dcoai/macaw_layers/blob/main/spec/01-kernel.md#documents-kernel)) and from `macaw_data`'s fault formatter, renamed once at the package split ([macaw#478](https://github.com/dcoai/macaw/blob/main/spec/00-overview.md#overview-packaging)).

| Module | What it is | § | Was |
|---|---|---|---|
| `Macaw.Base.Names` | names a value declares: strings, never atoms made from data | 1 | `Macaw.Layers.Names` |
| `Macaw.Base.Vocabulary` | closed vocabularies looked up by spelling | 2 | `Macaw.Layers.Vocabulary` |
| `Macaw.Base.Fault` | the fault `{path, reason}`, its order, the one formatter and the general words | 3 | `Macaw.Layers.Fault`, `Macaw.Data.Fault`'s sentence |
| `Macaw.Base.Version` | one version line per type, and stepwise migration | 4 | `Macaw.Layers.Version` |
| `Macaw.Base.Encoding`, `Macaw.Base.Digest` | the canonical encoding and digest, and a struct's canonical term | 5 | `Macaw.Layers.Document`'s encoding, `Macaw.Layers.Digest` |
| `Macaw.Base.Callback` | optional callbacks, found whether or not their module is loaded | 6 | `Macaw.Layers.Callback` |

## 1. Names {#base-names}

**A name a value declares is a string:** a source, a field, a variable, a frame, a style, a fragment's key. Elixir input may spell a name as an atom, which is read as the string of the same spelling with `Atom.to_string/1`, which makes no atom. Nothing in the base ever makes an atom from data.

`Macaw.Base.Names`:
- `is_name/1`, a guard: a string, or an atom other than `nil`, `true` and `false`.
- `name/1`: an atom's spelling (except `nil`, `true` and `false`), a string as it is, and any other value untouched, so a validator can name it as malformed.
- `name?/1`: `true` for a non-empty string or an atom other than `nil`, `true` and `false`; `false` for anything else, the empty string included.
- `category/1`: a category value as it is compared. An atom other than `nil`, `true` and `false` becomes its spelling; anything else stays as it is.
- `same?/2`: two category values are one when they are equal or spell the same, so `:ok` and `"ok"` are one value and `true` and `"true"` are not.
- `keys/1`: a plain map's keys as names, values untouched. A struct, or anything not a map, is returned unchanged.
- `key/2`: the key of a map that spells a name, as `{:ok, key}`: the name itself when the map has it, else a key of the other spelling (an atom key for a string name, or a string key for an atom name). `:error` when none does, and for a name that is neither a string nor an atom.
- `fetch/2`: `Map.fetch/2` by spelling, through `key/2`.

```test:names-name
name/1 reads :sales and "sales" as "sales", leaves nil, true, false, 3 and {:id, 1} untouched, and makes no atom
```

```test:names-predicate
name?/1 holds for "a" and :a and not for "", nil, true, false, 1 or a list; is_name/1 agrees in a guard for every value but ""
```

```test:names-category
category/1 turns :ok into "ok" and leaves nil, true, false, numbers and strings alone; same?/2 holds for :ok and "ok", and for 1 and 1, and not for true and "true"
```

```test:names-keys
keys/1 rewrites %{a: 1, "b" => 2} to %{"a" => 1, "b" => 2}, and returns a struct or a list unchanged
```

```test:names-key
key/2 and fetch/2 find a string name under an atom key and an atom name under a string key, prefer the exact key when both are present, and give :error for a missing name or one that is neither a string nor an atom
```

## 2. Closed vocabularies {#base-vocabulary}

**A closed vocabulary is read from a string by lookup.** A table maps each member's spelling to the member, built from the vocabulary's own list. A reader looks a string up in it and never makes an atom of one. Nor does it ask the node whether such an atom exists (`String.to_existing_atom/1`): that would let input probe the atom table, and make a read depend on which modules happen to be loaded. A string the table lacks is the caller's to refuse at its path.

`Macaw.Base.Vocabulary`:
- `table/1`: the table of a list of atoms, `%{"spelling" => atom}`, built once, in a module attribute wherever the list is known at compile time.
- `fetch/2`: `{:ok, member}` for a string the table (or, for a short list known only at run time, the list) has, else `:error`. Anything that is not a string is `:error`.
- `read/2`: the member a string spells, or the string itself, so a validator refuses it by type at its path.

```test:vocabulary-lookup
a table of [:title, :caption] fetches "title" as :title, gives :error for "footer", for :title and for 1, and the list form agrees with the table form
```

```test:vocabulary-no-atoms
reading 2 000 fresh strings through fetch/2 and read/2 makes none of them an atom, and read/2 returns each string as it was
```

## 3. Faults {#base-faults}

**A fault is `{path, reason}`.** The path is a list of keys and indexes from the value's root: atoms or strings for keys, non-negative integers for list positions. A key the type does not know stays at its own spelling, a string, so a fault can name it without an atom made (§1).

- **Every fault is reported, never just the first.** A reader collects them all.
- **Faults are ordered by path:** `Macaw.Base.Fault.sort/1` sorts by the path in Erlang term order, keeping the reader's order among faults at the same path.
- **One formatter words every fault,** `Macaw.Base.Fault.format/2`, as `path: words`.
  - `format_path/2` spells a path as a person reads it: keys joined by `.`, an index as `[i]`, so `[:marks, 0, :channels]` is `marks[0].channels`. The empty path is the root, named by the option `root:` (default `"document"`). A module in a path reads as Elixir writes it (`String`, never `Elixir.String`). A path comes from input and may hold any term: an element that is no key or index (a list, a map, a PID) is shown with `inspect/1`, and so is a path that is no proper list (`[:a | :b]`), whole, so spelling a path never fails.
  - `sentence/2` words an `{:error, reason}`'s term as one sentence: a list of faults each as `path: words`, joined by `"; "`, one fault the same way, or a bare reason as its words. Only a proper list is a list of faults: an improper one, even of faults, is a bare reason, judged before it is walked. Its root is `"value"` by default.
- **The words come from the caller first.** `words:` is a function, or a list of functions tried in order, each answering a reason's words or `nil` for a reason it doesn't word. A reason none of them words gets the general words below (`general/1`), and a reason with none at all is shown with `inspect/1`. So each package words its own reasons, and may word a general one in its own terms (macaw_data's `:unknown_key` reads "is not a key it takes"). `words/2` is that order alone. A formatter never fails on a reason it does not know.
- **Base words only the general reasons.** A package's own reasons (limits, URLs, colors and tags in macaw_layers; columns and windows in macaw_data) are worded by that package.

The general reasons and their words:

| Reason | Words |
|---|---|
| `:required` | is required |
| `:unknown_key` | is not a key of this node |
| `:key_spelling` | is a name spelled like a key of this document; it would read back as the key |
| `{:type, type}` | must be *type*, for the types below and their compounds; any other type is the package's to word |
| `{:enum, allowed}` | must be one of *allowed*, each shown with `inspect/1`, joined by `, ` |
| `{:unknown_atom, spelling}` | *spelling*, shown with `inspect/1`, is not an atom this reader knows; an adopter's atoms are given in vocabulary: |
| `{:newer_schema, needs, this}` | needs schema v*needs*, this is v*this* (§4) |
| `:not_data` | is not data, so it has no digest: a function, a PID, a reference, a port or an improper list (§5) |
| `{:json, message}` | JSON does not parse: *message* |

**Types.** `type_words/2` words a type as `{:type, type}` reads it after "must be". The general types: `:string` (a string), `:name` (a name: a non-empty string), `:integer` (an integer), `:non_neg_integer` (a non-negative integer), `:pos_integer` (a positive integer), `:number` (a number), `:positive` (a positive number), `:boolean` (true or false), `:map` (a map), `:list` (a list), `:keyword` (a keyword list), `:word` (lower-case words: letters, digits and _, starting with a letter), `:term` (a value with a document form: no function, PID, reference, port, tuple or struct), `:time` (an ISO 8601 time in UTC), `:utf8` (text in UTF-8) and `:string_key` (a string key, as JSON's are). The compounds, whatever their parts: `{:enum, allowed}` (one of *allowed*), `{:list, t}` (a list of *t*), `{:map, t}` (a map from names to *t*), `{:node, kind}` (a *kind* node) and `{:one_of, types}` (each type's words joined by ` or `). A package words its own leaf types inside the compounds by passing them as `type_words/2`'s second argument, so `{:type, {:list, :color_value}}` reads whole. A compound with a part nobody words is `nil`, and the reason falls whole to the package's `words:`.

```test:faults-sort
sort/1 orders faults by path, keys and indexes mixed, and keeps the given order of faults at one path; it is total over generated paths
```

```test:faults-path
format_path/2 spells [:marks, 0, :channels] as marks[0].channels, [:frames, "main", "wdth"] as frames.main.wdth, a module as Elixir writes it, and [] as the root option, "document" by default; an element that is no key or index, and a path that is no proper list, is shown with inspect/1, never raising
```

```test:faults-words
format/2 words each general reason as the table says, and every general type and compound inside {:type, _}
```

```test:faults-order
a caller's words come first, a function or a list tried in order: one that words a general reason its own way wins, one answering nil falls through to the next and then to the general words, and a reason nobody words is shown with inspect/1; type_words/2 words a compound with a package's leaf types and is nil when a part has no words
```

```test:faults-sentence
sentence/2 joins a list of faults with "; " under the root "value", words one fault and a bare reason, takes root: and words: as format/2 does, words an improper list (even of faults) as a bare reason, and over generated faults and reasons, improper lists among them, answers a string, never a raise
```

## 4. Version lines and migration {#base-versions}

**Each type has its own version line,** a positive integer that starts at 1 and rises by one with each change that needs a migration. A document carries its version as the stamp `"$version"`: a string key at the top of the document, in the map form and the JSON form alike. Two types' lines are independent: a new step for one moves no other.

A type implements the behavior `Macaw.Base.Version`:
- `current/0`, the type's current version;
- `step/2`, the pure migration of a document at one version to the next, `step(document, from)`, returning `{:ok, document}` at `from + 1`, or `{:error, faults}`. A step need not write the new stamp: `migrate/2` does.

`Macaw.Base.Version.stamp/0` is the stamp's key, `"$version"`.

`Macaw.Base.Version.check/2` reads a document's version before anything else of it:
- **A document with no stamp reads as current.**
- **A stamp above the type's current version is refused by name** as `{[], {:newer_schema, needs, this}}`, where *needs* is the stamp and *this* the type's current version. Nothing else of the document is read, and its other faults are not reported: the reader can't know what they mean.
- A stamp that is not a positive integer is `{["$version"], {:type, :pos_integer}}`.

`Macaw.Base.Version.migrate/2` brings a document to the type's current version:
- a document at the current version, or with no stamp, is returned as it is, carrying the current stamp;
- **an older one is migrated step by step,** each `step/2` in turn from the stamp to current, purely: no I/O, no clock, no process. The result carries the current stamp;
- a step's faults stop the migration and are returned, ordered by path;
- a newer or malformed stamp is refused by `check/2` before any step runs.

```test:versions-unstamped
a document with no stamp checks as the type's current version, and migrates unchanged but for the current stamp
```

```test:versions-newer
a stamp above current is {[], {:newer_schema, needs, this}} alone, before any step runs and whatever else the document holds; a stamp of 0, -1, 1.0, "2" or nil is {["$version"], {:type, :pos_integer}}
```

```test:versions-steps
a document at version 1 of a type at version 3 runs step 1 then step 2, in order, each seeing the stamp it migrates from, and ends at version 3; one at the current version runs no step
```

```test:versions-lines
two types with their own lines migrate independently: a document of one is read against its own current version, never the other's
```

```test:versions-step-faults
a step's faults stop the migration: no later step runs, and the faults come back ordered by path
```

```test:versions-pure
over generated documents and versions, migrating gives the same result twice, and migrating a migrated document changes nothing
```

## 5. The canonical encoding and digest {#base-digest}

**`Macaw.Base.Encoding.digest/1` fingerprints a value: the term itself, never a representation of it.** It takes any data term and returns 64 lowercase hex characters, the SHA-256 of the term's **canonical encoding**. A value has one digest however it was built and whatever form it is later written in. Its map form or JSON form is another term with a digest of its own, so identity never depends on a representation existing (macaw#188).

The canonical encoding is one version byte, `1`, then the term, every part tagged by its type and self-delimiting. Sizes are unsigned 64-bit and every number is big-endian:

| Term | Encoding |
|---|---|
| an atom (`nil`, `true` and `false` too) | `a`, its name's byte size, its name in UTF-8 |
| a binary | `b`, its byte size, its bytes |
| a bitstring of another size | `s`, its bit size, its bits padded with zeros to a whole byte |
| an integer, of any size | `i`, the byte size of its decimal spelling, that spelling (`-` for a negative) |
| a float | `f`, its IEEE 754 64-bit form |
| a list | `l`, its length, each element |
| a tuple | `t`, its size, each element |
| a map | `m`, its size, then each key's encoding followed by its value's, ordered by the keys' encodings bytewise |

- **Key order never matters,** and different terms have different encodings: `1` and `1.0`, `0.0` and `-0.0` (as under `===`), `:a` and `"a"`, `{:a}` and `[:a]`, a map holding `nil` and one lacking the key.
- **A struct is its canonical term** (`Macaw.Base.Digest.canonical/1`), encoded in its place wherever it appears, nested in maps, lists and tuples too. The fallback, for every struct whose type doesn't implement the protocol, is its map, `__struct__` and all. So a `DateTime` carries its zone, offset and precision, two `DateTime`s at one instant in different zones differ, and a struct differs from its bare map.
- **A struct whose fields are a layout of its contents implements the protocol,** answering the term its identity is (a chunked table, its columns' values whatever the chunks), so equal values laid out differently get one digest. The answer must be data and is encoded as any term is, a struct in it by its own canonical term.
- **The encoding is exposed:** `Encoding.encode/1` is a term's encoding without the version byte, `{:ok, iodata}`, and `Encoding.version/0` that byte, so `digest(t)` is the SHA-256 of `version()` followed by `encode(t)`'s bytes. A type whose canonical term is large hashes its parts as it goes and gets the same digest, with no second encoder of its own.
- **A term that is not data is a fault, never a raise:** a function, a PID, a reference, a port or an improper list is `:not_data` at its path, every one, and `digest/1` and `encode/1` answer `{:error, faults}` (a map key that is not data at its entry's path). `digest/1` answers `{:ok, digest}` otherwise. `digest!/1` and `encode!/1` raise `ArgumentError` there, naming the paths, for a value the caller built and knows is data.

Records, base renders and bundles cite a value by its digest. **The canonical encoding is part of the family's contract.** Changing it changes every digest, so it changes only with a new major version, and its version byte is what such a change would move. It moved here from `macaw_layers`' `Document.digest/1` unchanged: every digest made there is the digest made here.

```test:digest-order
over generated data terms (atoms, strings, integers beyond 64 bits, floats, dates, times, structs, lists, tuples, and maps with atom and string keys), the digest is unchanged by reordering keys at any depth, and is 64 lowercase hex characters
```

```test:digest-differs
over generated pairs of different terms, the digests differ; 1 and 1.0, 0.0 and -0.0, :a and "a", {:a} and [:a], a held nil and a missing key, a bitstring and its padded binary, a struct and its map, and two DateTimes differing only in precision or zone each differ
```

```test:digest-golden
fixed values' digests are the recorded ones, computed independently from this section's table and equal to those macaw_layers recorded, so any change to the encoding fails the test
```

```test:digest-canonical
a struct implementing the protocol digests as its canonical term, alone and nested in a map, a list and a tuple, so two layouts of one value share a digest; a struct without an implementation digests as its map; over generated data terms the digest is the SHA-256 of the version byte and encode/1
```

```test:digest-not-data
a function, a PID, a reference and an improper list are each :not_data at the root, and every term that is not data in a map, a list and a tuple, keys too, is :not_data at its path, all at once; digest!/1 and encode!/1 raise naming the paths
```

## 6. Optional callbacks {#base-callbacks}

**An optional callback is found whether or not its module is loaded.** A behavior's optional callbacks (a type's `encode_value/1`, `identity/2`, `current/0` and the rest, in whichever package defines the behavior) are asked for through `Macaw.Base.Callback.exported?/3`, which loads the module before it answers. `function_exported?/3` alone answers `false` for a module the VM hasn't loaded yet, and modules load lazily in dev, test and `iex`: a bare check would take, silently, the path of a type that lacks the callback, depending on what ran first. A module that can't be loaded raises: a type that doesn't exist is a mistake, not a type without the callback.

CI refuses a bare `function_exported?/3` anywhere in `lib/` but `Macaw.Base.Callback` (`ci/callbacks.exs`). Each package that asks for optional callbacks keeps the same check over its own `lib/`.

```test:callbacks-unloaded
with a module purged and unloaded first, exported?/3 finds its optional callback and answers false for one it doesn't define, and the module is loaded after; a module that doesn't exist raises
```
