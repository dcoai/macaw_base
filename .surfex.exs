# Surfex keeps this library's spec, tests and code aligned (spec/00 §2). Spec units are
# the spec's headings, identified by their `{#anchor}`; each carries its test hints.
[
  sources: ["spec/*.md"],
  heading_ids: ~r/\{#(?<id>[a-z0-9-]+)\}\s*$/,
  tests: ["test/**/*_test.exs"],
  require: [code: [:implements, :excuses], test_hint: [:verifies]],
  adoption: :trust,
  # Type specs document the functions' contracts; the functions carry the relation
  # (a test can exercise a function, never a type).
  classes: [{"type", "types document the functions' contracts, which carry the relation"}],
  rules: [%{class: "type", kinds: [:type]}],
  # The spec's index describes the files; it asserts nothing a test checks.
  spec_classes: [
    {"orientation", "indexes the spec's files; asserts nothing a test checks",
     files: ["spec/README.md"]}
  ],
  issues: [
    command: ["glab", "issue", "view", "{n}", "--repo", "{project}", "-F", "json"],
    state: "state",
    project: "dco-tek/macaw/macaw_base"
  ]
]
