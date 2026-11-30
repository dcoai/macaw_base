defmodule Macaw.Base.OverviewTest do
  # What spec/00 asserts of the library as a whole: no dependency at runtime (§2), and
  # errors answered as values (§3).
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Macaw.Base.{Encoding, Fault}

  @tag verifies: "base-dependencies-none"
  test "mix.exs names no dependency outside dev and test" do
    runtime =
      for {name, _requirement, opts} <- Mix.Project.config()[:deps] |> Enum.map(&dep/1),
          not Keyword.has_key?(opts, :only),
          do: name

    assert runtime == []
  end

  defp dep({name, opts}) when is_list(opts), do: {name, nil, opts}
  defp dep({name, requirement}), do: {name, requirement, []}
  defp dep({name, requirement, opts}) when is_list(opts), do: {name, requirement, opts}

  # Terms that are data and terms that aren't, nested: what a caller may hand the digest.
  defp anything do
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
        map(list_of(inner, max_length: 3), &List.to_tuple/1),
        map_of(inner, inner, max_length: 3)
      ])
    end)
  end

  @tag verifies: "base-errors-values"
  property "the digest answers a value for any term, and every fault it gives is worded" do
    check all(t <- anything()) do
      case Encoding.digest(t) do
        {:ok, digest} ->
          assert digest =~ ~r/\A[0-9a-f]{64}\z/
          assert {:ok, _bytes} = Encoding.encode(t)

        {:error, [_ | _] = faults} ->
          assert Enum.all?(faults, &match?({_path, :not_data}, &1))
          assert Encoding.encode(t) == {:error, faults}
          assert is_binary(Fault.sentence(faults))
          assert Enum.all?(faults, &is_binary(Fault.format(&1)))
      end
    end
  end
end
