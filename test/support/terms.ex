defmodule Macaw.Base.Test.Terms do
  @moduledoc """
  "Any term" for the properties that say nothing raises on input (spec/00 §3, #5).

  StreamData's `term/0` never generates an improper list, and `list_of/2` always makes a
  proper one, so a property over them alone can't find a function that walks a list it was
  given without judging it first. These generators add what input may hold and those
  don't: improper lists, as a value, as a path, and as the tail of a list of faults, plus
  terms that aren't data (a pid, a reference, a function).
  """

  import StreamData

  @doc "Any term, nested: data and not, improper lists among them."
  @spec anything() :: StreamData.t(term())
  def anything do
    leaf =
      one_of([
        term(),
        constant(self()),
        constant(make_ref()),
        constant(fn -> :ok end),
        constant([1 | 2])
      ])

    tree(leaf, fn inner ->
      one_of([
        list_of(inner, max_length: 3),
        improper(inner),
        map(list_of(inner, max_length: 3), &List.to_tuple/1),
        map_of(inner, inner, max_length: 3)
      ])
    end)
  end

  @doc "A path as input may give it: proper or improper, of names, indexes or any term."
  @spec path() :: StreamData.t(term())
  def path do
    element = one_of([atom(:alphanumeric), integer(0..9), anything()])
    one_of([list_of(element, max_length: 3), improper(element)])
  end

  @doc """
  What may be handed to a formatter as a reason: any term, a fault, a list of faults, and a
  list of faults with an improper tail.
  """
  @spec reason() :: StreamData.t(term())
  def reason do
    fault = tuple({path(), anything()})

    one_of([
      anything(),
      fault,
      list_of(fault, min_length: 1, max_length: 3),
      map(tuple({list_of(fault, min_length: 1, max_length: 3), anything()}), fn {faults, tail} ->
        improper_of(faults, tail)
      end)
    ])
  end

  # A non-empty list whose tail is a term that is not a list, so the list is improper.
  defp improper(inner) do
    map(tuple({list_of(inner, min_length: 1, max_length: 3), inner}), fn {items, tail} ->
      improper_of(items, tail)
    end)
  end

  defp improper_of(items, tail) when is_list(tail), do: improper_of(items, {tail})
  defp improper_of(items, tail), do: items ++ tail
end
