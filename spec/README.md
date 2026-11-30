# macaw_base specification

`macaw_base` is what every Macaw package shares: names, closed vocabularies, faults and their formatter, version lines, the canonical encoding and digest, and optional callbacks. Each Macaw package has its own spec in its own repository; this is `macaw_base`'s. The family's overview, vocabulary and package map are in [macaw's spec](https://github.com/dcoai/macaw/blob/main/spec/README.md).

| File | Covers | Status |
|---|---|---|
| [00 — Overview](00-overview.md) | what `macaw_base` holds, what it depends on, errors as values | |
| [01 — The base](01-base.md) | names, vocabularies, faults and the formatter, version lines, the encoding and digest, optional callbacks | moved from macaw_layers spec/01 §1–§4, §7, §9 and macaw_data's fault formatter (macaw#478) |
