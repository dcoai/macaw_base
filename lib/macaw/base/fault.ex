defmodule Macaw.Base.Fault do
  @moduledoc """
  A fault, `{path, reason}`, and the one formatter that words it (spec/01 §3).

  The path runs from the value's root: atoms or strings for keys, non-negative integers for
  list positions. A key the type does not know stays at its own spelling, a string. Every
  fault is reported, never just the first, ordered by path (`sort/1`).

  `format/2` words a fault as `path: words`, and `sentence/2` an `{:error, reason}`'s term
  as one sentence. **The words come from the caller first:** each function given as
  `words:` in turn, answering words or `nil` for a reason it doesn't word; then base's
  general words (`general/1`); then the reason as its term. So a package words its own
  reasons, and may word a general one in its own terms:

      iex> Macaw.Base.Fault.format({[:frames, "main", "wdth"], :unknown_key})
      "frames.main.wdth: is not a key of this node"
      iex> Macaw.Base.Fault.format({[], {:newer_schema, 4, 3}}, root: "design")
      "design: needs schema v4, this is v3"
      iex> Macaw.Base.Fault.format({[:x], :unknown_key}, words: &if(&1 == :unknown_key, do: "is not a key it takes"))
      "x: is not a key it takes"

  The formatter is visualize's `Visualize.Chart.Validator.format/1` and the general part of
  its wording, by way of `Macaw.Layers.Fault`, with `Macaw.Data.Fault`'s sentence and its
  order of words merged in.
  """

  @typedoc "Where a fault is: keys and list positions from the value's root."
  @type path :: [atom() | String.t() | non_neg_integer()]

  @typedoc "A fault: where, and why."
  @type t :: {path(), reason :: term()}

  @typedoc "A package's words for a reason, `nil` for a reason it doesn't word."
  @type words :: (term() -> String.t() | nil)

  @typedoc "`format/2`'s and `sentence/2`'s options."
  @type option :: {:root, String.t()} | {:words, words() | [words()]}

  @doc "Faults ordered by path, keeping the given order of faults at one path."
  @spec sort([t()]) :: [t()]
  def sort(faults) when is_list(faults), do: Enum.sort_by(faults, &elem(&1, 0))

  @doc """
  A fault as `path: words`.

  Options:
  - `root:` the name of the empty path, `"document"` by default;
  - `words:` a function, or a list of them tried in order, that words a reason or answers
    `nil`. A reason none of them words is worded by `general/1`, else shown with
    `inspect/1`.
  """
  @spec format(t(), [option()]) :: String.t()
  def format({path, reason}, opts \\ []) do
    "#{format_path(path, opts)}: #{words(reason, opts)}"
  end

  @doc """
  A path as a person reads it: keys joined by `.`, an index as `[i]`, and the empty path
  as the root's name.

      iex> Macaw.Base.Fault.format_path([:marks, 0, :channels])
      "marks[0].channels"
      iex> Macaw.Base.Fault.format_path([])
      "document"

  A module in a path reads as Elixir writes it, and an element that is no name or index, or
  a path that is no proper list, is shown as its term:

      iex> Macaw.Base.Fault.format_path([:readers, String])
      "readers.String"
      iex> Macaw.Base.Fault.format({[[nil], %{}], :unknown_key})
      "[nil].%{}: is not a key of this node"
  """
  @spec format_path(path(), [option()]) :: String.t()
  def format_path(path, opts \\ [])
  def format_path([], opts), do: Keyword.get(opts, :root, "document")

  def format_path(path, _opts) do
    if proper?(path), do: spell(path), else: inspect(path)
  end

  # A proper path, element by element; an improper one is shown whole as its term (#5).
  defp spell(path) do
    Enum.reduce(path, "", fn
      i, acc when is_integer(i) -> "#{acc}[#{i}]"
      k, "" -> segment(k)
      k, acc -> "#{acc}.#{segment(k)}"
    end)
  end

  # A path comes from input, so an element that is not a name is shown as its term, never
  # interpolated: a list or a map in a path would raise. A module reads as Elixir writes
  # it, `String`, not `Elixir.String`.
  defp segment(k) when is_atom(k) do
    case Atom.to_string(k) do
      "Elixir." <> _ -> inspect(k)
      spelling -> spelling
    end
  end

  defp segment(k) when is_binary(k), do: k
  defp segment(k), do: inspect(k)

  @doc """
  An `{:error, reason}`'s term as one sentence: each fault of a list as `path: words`,
  joined by `"; "`, one fault the same way, or a bare reason's words. The empty path is
  named `"value"` unless `root:` says otherwise; `words:` is as `format/2`'s.

      iex> Macaw.Base.Fault.sentence([{[:temp], :required}, {[:at, 1], {:type, :integer}}])
      "temp: is required; at[1]: must be an integer"
      iex> Macaw.Base.Fault.sentence(:required)
      "is required"
  """
  @spec sentence(term(), [option()]) :: String.t()
  def sentence(reason, opts \\ []) do
    opts = Keyword.put_new(opts, :root, "value")

    cond do
      fault?(reason) -> format(reason, opts)
      faults?(reason) -> Enum.map_join(reason, "; ", &format(&1, opts))
      true -> words(reason, opts)
    end
  end

  defp fault?({path, _reason}) when is_list(path), do: true
  defp fault?(_other), do: false

  # A list of faults is proper: an improper list is judged before it is walked, and is a
  # bare reason (#5).
  defp faults?([_ | _] = list), do: proper?(list) and Enum.all?(list, &fault?/1)
  defp faults?(_other), do: false

  defp proper?([]), do: true
  defp proper?([_ | tail]), do: proper?(tail)
  defp proper?(_tail), do: false

  @doc """
  A reason's words: the caller's `words:` in turn, then `general/1`, then the reason shown
  with `inspect/1`. Never fails, whatever the reason.
  """
  @spec words(term(), [option()]) :: String.t()
  def words(reason, opts \\ []) do
    opts
    |> Keyword.get(:words, [])
    |> List.wrap()
    |> Enum.find_value(fn words -> words.(reason) end)
    |> case do
      nil -> general(reason) || inspect(reason)
      words -> words
    end
  end

  @doc """
  The general words for a reason every package may answer, `nil` for any other: a
  package's own reasons are its own to word, given as `words:`.

      iex> Macaw.Base.Fault.general({:enum, [:asc, :desc]})
      "must be one of :asc, :desc"
      iex> Macaw.Base.Fault.general({:limit, :bytes, 10, 12})
      nil
  """
  @spec general(term()) :: String.t() | nil
  def general(:required), do: "is required"
  def general(:unknown_key), do: "is not a key of this node"

  def general(:key_spelling),
    do: "is a name spelled like a key of this document; it would read back as the key"

  def general({:type, type}) do
    case type_words(type) do
      nil -> nil
      words -> "must be " <> words
    end
  end

  def general({:enum, allowed}) when is_list(allowed), do: "must be one of #{list(allowed)}"

  def general({:unknown_atom, spelling}),
    do:
      "#{inspect(spelling)} is not an atom this reader knows; an adopter's atoms are given " <>
        "in vocabulary:"

  def general({:newer_schema, needs, this}), do: "needs schema v#{needs}, this is v#{this}"

  def general(:not_data),
    do:
      "is not data, so it has no digest: a function, a PID, a reference, a port or an " <>
        "improper list"

  def general({:json, message}), do: "JSON does not parse: #{message}"
  def general(_reason), do: nil

  @doc """
  A type's words as `{:type, type}` reads them after "must be": base's general types, and
  the compounds of any type, each part worded by base or by `leaf`, a package's words for
  its own leaf types (`nil` for one it doesn't word). `nil` when a part has no words, so
  the whole reason falls to the package.

      iex> Macaw.Base.Fault.type_words({:list, :pos_integer})
      "a list of a positive integer"
      iex> Macaw.Base.Fault.type_words({:list, :color}, &if(&1 == :color, do: "a color"))
      "a list of a color"
      iex> Macaw.Base.Fault.type_words({:list, :color})
      nil
  """
  @spec type_words(term(), (term() -> String.t() | nil)) :: String.t() | nil
  def type_words(type, leaf \\ fn _type -> nil end)
  def type_words({:enum, allowed}, _leaf) when is_list(allowed), do: "one of #{list(allowed)}"
  def type_words({:list, t}, leaf), do: part(t, leaf, &"a list of #{&1}")
  def type_words({:map, t}, leaf), do: part(t, leaf, &"a map from names to #{&1}")
  def type_words({:node, kind}, _leaf), do: "a #{kind} node"

  def type_words({:one_of, types}, leaf) when is_list(types) do
    words = Enum.map(types, &type_words(&1, leaf))
    if Enum.any?(words, &is_nil/1), do: nil, else: Enum.join(words, " or ")
  end

  def type_words(type, leaf), do: leaf_words(type) || leaf.(type)

  defp part(type, leaf, wrap) do
    case type_words(type, leaf) do
      nil -> nil
      words -> wrap.(words)
    end
  end

  defp leaf_words(:string), do: "a string"
  defp leaf_words(:name), do: "a name: a non-empty string"
  defp leaf_words(:integer), do: "an integer"
  defp leaf_words(:non_neg_integer), do: "a non-negative integer"
  defp leaf_words(:pos_integer), do: "a positive integer"
  defp leaf_words(:number), do: "a number"
  defp leaf_words(:positive), do: "a positive number"
  defp leaf_words(:boolean), do: "true or false"
  defp leaf_words(:map), do: "a map"
  defp leaf_words(:list), do: "a list"
  defp leaf_words(:keyword), do: "a keyword list"
  defp leaf_words(:word), do: "lower-case words: letters, digits and _, starting with a letter"

  defp leaf_words(:term),
    do: "a value with a document form: no function, PID, reference, port, tuple or struct"

  defp leaf_words(:time), do: "an ISO 8601 time in UTC"
  defp leaf_words(:utf8), do: "text in UTF-8"
  defp leaf_words(:string_key), do: "a string key, as JSON's are"
  defp leaf_words(_type), do: nil

  defp list(values), do: Enum.map_join(values, ", ", &inspect/1)
end
