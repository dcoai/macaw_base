# 00 — Overview {#base-overview}

## 1. What macaw_base holds {#base-holds}

`macaw_base` is what every Macaw package shares ([macaw#478](https://github.com/dcoai/macaw/blob/main/spec/00-overview.md#overview-packaging), decision 1). It is the root of the family's dependency graph, and it depends on nothing:
- **names** a value declares: strings, never atoms made from data ([01 §1](01-base.md#base-names));
- **closed vocabularies**, read from a string by lookup ([01 §2](01-base.md#base-vocabulary));
- **faults** and their one formatter, with the general words every package shares; each package words its own reasons ([01 §3](01-base.md#base-faults));
- **version lines** and stepwise migration ([01 §4](01-base.md#base-versions));
- **the canonical encoding and digest**, a value's identity as a term ([01 §5](01-base.md#base-digest));
- **optional callbacks**, found whether or not their module is loaded ([01 §6](01-base.md#base-callbacks)).

It knows nothing of documents, their forms, themes, data, units or rendering. Those belong to the packages built on it: `macaw_layers` (documents and themes), `macaw_units` (units as meaning), `macaw_data` and the rest. The modules came from `macaw_layers` (`Macaw.Layers.{Names, Vocabulary, Fault, Version, Digest, Callback}` and `Document`'s encoding) and from `macaw_data` (`Macaw.Data.Fault`'s formatter). They move here so a package that needs only these pieces doesn't carry the document layer.

## 2. Dependencies {#base-dependencies}

**None at runtime beyond Elixir and OTP** (`:crypto` for the digest's SHA-256), so every Macaw package, and an adopter using no other, can depend on it. In dev and test only: `stream_data` for properties, `ex_doc` for the docs, and `surfex`, which keeps the spec, tests and code aligned.

**The family's CI scripts are vendored, and a drifted copy fails.** `ci/advisories.exs`, `ci/raises.exs`, `ci/release_guard.exs`, `ci/rules.exs`, `ci/spec_links.exs` and `ci/stress.exs` are copied byte for byte from claude-tools' `macaw_ci/`, the family's reference, because CI can't reach it. `ci/vendored_manifest.exs` holds each copy's SHA-256 as vendored, and CI's `vendored` job (`ci/vendored.exs`) fails on a listed copy that is missing or differs from its hash, and on a manifest that lists none. A reference that moved on is seen only where the reference is, so `mix hex.publish` first runs `ci/vendored.exs --reference` before the release guard: a family script not vendored, a vendored one the family dropped, a copy unlike the reference's and a missing reference each fail. `ci/vendored.exs --vendor` copies the reference in and rewrites the manifest, so the manifest is never edited by hand. `ci/vendored.exs` is macaw_data's script, copied here, not a family copy.

```test:base-dependencies-none
mix.exs names no dependency outside dev and test
```

## 3. Errors are values {#base-errors}

**A failure is answered as a value, and a raise is asked for by name** ([macaw 00 §4.3](https://github.com/dcoai/macaw/blob/main/spec/00-overview.md#core-errors)):
- **Every public function that can fail on its input** answers `{:ok, value}` or `{:error, faults}`, every fault by path, or `:ok`.
- **A function raises only as the `!` twin** of a value-answering function of the same name and arity (`Encoding.digest!/1` beside `digest/1`, `encode!/1` beside `encode/1`), so a caller who knows its value is data asks for the raise by name.
- **Nothing raises, throws or exits on input,** implicit raises included: a fault's path is shown as its term when it is no name or index, and a value that isn't data has no digest, as a fault.
- **A callback an adopter supplies** (a type's `step/2`, a struct's canonical term) may raise; base never catches it.
- **`Callback.exported?/3` raises for a module that can't be loaded:** a type that doesn't exist is the caller's mistake, never input ([01 §6](01-base.md#base-callbacks)).
- **Enforced in CI:** `ci/raises.exs`, the family's copy, fails on an explicit `raise`, `throw` or `exit` in `lib/` outside `ci/raises_allowlist.exs`, which names each by function with its class and reason. Implicit raises are guarded by property tests: over generated terms and faults, `Encoding.digest/1`, `encode/1`, `Fault.format/2` and `Fault.sentence/2` answer a value.

**The family's rules for tests and state hold here** ([macaw 00 §4.4](https://github.com/dcoai/macaw/blob/main/spec/00-overview.md#core-tests-state)): no sleep, clock-timed code or atom count in a test, and no application environment read in `lib/`, checked by `ci/rules.exs`, the family's copy. Optional callbacks are asked for through `Callback.exported?/3`, never a bare `function_exported?/3`, checked by `ci/callbacks.exs`.

```test:base-errors-values
over generated terms and faults, Encoding.digest/1 and encode/1 answer {:ok, _} or :not_data faults, and Fault.format/2 and Fault.sentence/2 word every fault, never a raise
```
