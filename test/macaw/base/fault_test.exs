defmodule Macaw.Base.FaultTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Macaw.Base.Fault
  alias Macaw.Base.Test.Terms

  doctest Fault

  @tag verifies: "faults-sort"
  test "faults are ordered by path, and faults at one path keep their order" do
    faults = [
      {[:marks, 1], :b},
      {[:marks, 0, "x"], :c},
      {[], :root},
      {[:marks, 1], :a},
      {[:frames], :d}
    ]

    assert Fault.sort(faults) == [
             {[], :root},
             {[:frames], :d},
             {[:marks, 0, "x"], :c},
             {[:marks, 1], :b},
             {[:marks, 1], :a}
           ]
  end

  @tag verifies: "faults-sort"
  property "sorting is total over generated paths, ordered and stable" do
    segment = one_of([atom(:alphanumeric), string(:alphanumeric), integer(0..20)])

    check all(faults <- list_of(tuple({list_of(segment, max_length: 4), integer()}))) do
      sorted = Fault.sort(faults)
      paths = Enum.map(sorted, &elem(&1, 0))
      assert paths == Enum.sort(paths)
      assert Enum.sort(sorted) == Enum.sort(faults)

      # Stable: at each path, the reasons in the order they were given.
      for path <- Enum.uniq(paths) do
        given = for {^path, r} <- faults, do: r
        kept = for {^path, r} <- sorted, do: r
        assert kept == given
      end
    end
  end

  @tag verifies: "faults-path"
  test "a path reads as keys joined by dots and indexes in brackets, the root by its name" do
    assert Fault.format_path([:marks, 0, :channels]) == "marks[0].channels"
    assert Fault.format_path([:frames, "main", "wdth"]) == "frames.main.wdth"
    assert Fault.format_path([0, :a]) == "[0].a"
    assert Fault.format_path([]) == "document"
    assert Fault.format_path([], root: "design") == "design"
    assert Fault.format({[], :required}, root: "design") == "design: is required"

    # A module reads as Elixir writes it.
    assert Fault.format_path([:readers, String, 0]) == "readers.String[0]"
    assert Fault.format_path([Macaw.Base.Fault]) == "Macaw.Base.Fault"

    # A path from input may hold any term: one that is no key or index is inspected.
    assert Fault.format_path([[nil], %{a: 1}, {:x}, 2]) == "[nil].%{a: 1}.{:x}[2]"
    assert Fault.format({[:a, [[1]]], :unknown_key}) == "a.[[1]]: is not a key of this node"
  end

  @tag verifies: "faults-path"
  property "spelling a path never fails, whatever it holds" do
    check all(path <- Terms.path()) do
      assert is_binary(Fault.format_path(path))
    end
  end

  @tag verifies: "faults-words"
  test "every general reason, as spec/01 §3's table says" do
    words = fn reason -> Fault.format({[:k], reason}) |> String.replace_prefix("k: ", "") end

    assert words.(:required) == "is required"
    assert words.(:unknown_key) == "is not a key of this node"

    assert words.(:key_spelling) ==
             "is a name spelled like a key of this document; it would read back as the key"

    assert words.({:enum, [:a, :b]}) == "must be one of :a, :b"

    assert words.({:unknown_atom, "wide"}) ==
             ~s("wide" is not an atom this reader knows; an adopter's atoms are given in vocabulary:)

    assert words.({:newer_schema, 4, 3}) == "needs schema v4, this is v3"
    assert words.({:json, "unexpected byte"}) == "JSON does not parse: unexpected byte"

    assert words.(:not_data) ==
             "is not data, so it has no digest: a function, a PID, a reference, a port or an improper list"

    for {type, expected} <- [
          string: "a string",
          name: "a name: a non-empty string",
          integer: "an integer",
          non_neg_integer: "a non-negative integer",
          pos_integer: "a positive integer",
          number: "a number",
          positive: "a positive number",
          boolean: "true or false",
          map: "a map",
          list: "a list",
          keyword: "a keyword list",
          word: "lower-case words: letters, digits and _, starting with a letter",
          term:
            "a value with a document form: no function, PID, reference, port, tuple or struct",
          time: "an ISO 8601 time in UTC",
          utf8: "text in UTF-8",
          string_key: "a string key, as JSON's are"
        ] do
      assert words.({:type, type}) == "must be #{expected}"
      assert Fault.general({:type, type}) == "must be #{expected}"
    end

    assert words.({:type, {:enum, [:x]}}) == "must be one of :x"
    assert words.({:type, {:list, :string}}) == "must be a list of a string"
    assert words.({:type, {:map, :number}}) == "must be a map from names to a number"
    assert words.({:type, {:node, :frame}}) == "must be a frame node"

    assert words.({:type, {:one_of, [:string, {:list, :integer}]}}) ==
             "must be a string or a list of an integer"

    # A package's own reasons are not base's.
    for reason <- [{:limit, :bytes, 10, 12}, {:url, :http}, {:unknown_tag, "$x"}, :overflow],
        do: assert(Fault.general(reason) == nil)
  end

  @tag verifies: "faults-order"
  test "the caller's words come first, in order; nil falls through to the general words" do
    own = fn
      :unknown_key -> "is not a key it takes"
      {:cycle, name} -> "#{name} is in a cycle"
      _other -> nil
    end

    library = fn
      {:cycle, _} -> "never reached: the first function words it"
      {:length, n} -> "must hold #{n} values"
      _other -> nil
    end

    opts = [words: [own, library]]

    # A package may word a general reason in its own terms.
    assert Fault.format({[:a], :unknown_key}, opts) == "a: is not a key it takes"
    # The first function that words a reason wins; the next gets what it doesn't word.
    assert Fault.format({[:a], {:cycle, "x"}}, opts) == "a: x is in a cycle"
    assert Fault.format({[:a], {:length, 3}}, opts) == "a: must hold 3 values"
    # A reason none of them words gets the general words, then its term.
    assert Fault.format({[:a], :required}, opts) == "a: is required"
    assert Fault.format({[:a], {:weird, 1}}, opts) == "a: {:weird, 1}"
    assert Fault.words({:weird, 1}) == "{:weird, 1}"

    # One function, not a list, is the same.
    assert Fault.format({[:a], :unknown_key}, words: own) == "a: is not a key it takes"
  end

  @tag verifies: "faults-order"
  test "type_words/2 words a compound with a package's leaf types, else nil" do
    leaf = fn
      :color -> "a color"
      _other -> nil
    end

    assert Fault.type_words({:list, :color}, leaf) == "a list of a color"

    assert Fault.type_words({:one_of, [:string, {:map, :color}]}, leaf) ==
             "a string or a map from names to a color"

    # A compound with a part nobody words is nil, and the reason falls to the package whole.
    assert Fault.type_words({:list, :color}) == nil
    assert Fault.type_words({:one_of, [:string, :shape]}, leaf) == nil
    assert Fault.general({:type, {:list, :color}}) == nil

    assert Fault.format({[:a], {:type, {:list, :color}}}) ==
             "a: {:type, {:list, :color}}"

    words = fn
      {:type, t} -> with w when is_binary(w) <- Fault.type_words(t, leaf), do: "must be " <> w
      _other -> nil
    end

    assert Fault.format({[:a], {:type, {:list, :color}}}, words: words) ==
             "a: must be a list of a color"
  end

  @tag verifies: "faults-sentence"
  test "sentence/2 words a list of faults, one fault and a bare reason" do
    assert Fault.sentence([{[:temp], :required}, {[:at, 1], {:type, :integer}}]) ==
             "temp: is required; at[1]: must be an integer"

    assert Fault.sentence({[], :required}) == "value: is required"
    assert Fault.sentence([{[], :required}], root: "source") == "source: is required"
    assert Fault.sentence(:required) == "is required"
    assert Fault.sentence({:weird, 1}) == "{:weird, 1}"

    # A list that is not all faults is a bare reason, worded whole.
    assert Fault.sentence([:a, :b]) == "[:a, :b]"
    assert Fault.sentence([]) == "[]"

    own = fn
      {:rank, r} -> "is a tensor of rank #{r}"
      _other -> nil
    end

    assert Fault.sentence([{[], {:rank, 3}}], root: "source", words: own) ==
             "source: is a tensor of rank 3"

    assert Fault.sentence({:rank, 3}, words: own) == "is a tensor of rank 3"
  end

  @tag verifies: "faults-sentence"
  test "an improper list is a reason, and an improper path is shown as its term (#5)" do
    # Found by macaw_format's property: Enum.all?/2 raised walking the list.
    assert Fault.sentence([{[], false} | false]) == "[{[], false} | false]"

    assert Fault.sentence([{[:a], :required} | :x]) ==
             "[{[:a], :required} | :x]"

    assert Fault.format({[:a | :b], :required}) == "[:a | :b]: is required"
    assert Fault.format_path([:a, 1 | :b]) == "[:a, 1 | :b]"
  end

  @tag verifies: "faults-sentence"
  property "format/2 and sentence/2 word any reason and any fault, improper lists included" do
    check all(reason <- Terms.reason(), path <- Terms.path()) do
      assert is_binary(Fault.format({path, reason}))
      assert is_binary(Fault.format_path(path))
      assert is_binary(Fault.sentence(reason))
      assert is_binary(Fault.sentence([{path, reason}]))
    end
  end

  @tag verifies: "base-faults"
  test "a reader's faults, every one, ordered by path and each worded by the one formatter" do
    # As a reader reports them: in the order it met them, an unknown key at its own spelling.
    faults = [
      {[:frames, "main", "wdth"], :unknown_key},
      {[:marks, 0, :channels], :required},
      {[], {:newer_schema, 2, 1}},
      {[:marks, 0, :x], {:type, :number}}
    ]

    assert faults |> Fault.sort() |> Enum.map(&Fault.format(&1, root: "design")) == [
             "design: needs schema v2, this is v1",
             "frames.main.wdth: is not a key of this node",
             "marks[0].channels: is required",
             "marks[0].x: must be a number"
           ]

    # The same faults as the one sentence an `{:error, faults}` reads as, and with a tail
    # that makes the list improper, a bare reason, never a raise (#5).
    assert faults |> Fault.sort() |> Fault.sentence(root: "design") ==
             "design: needs schema v2, this is v1; frames.main.wdth: is not a key of this node; " <>
               "marks[0].channels: is required; marks[0].x: must be a number"

    assert Fault.sentence(faults ++ :tail) == inspect(faults ++ :tail)
  end
end
