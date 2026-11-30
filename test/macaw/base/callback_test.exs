defmodule Macaw.Base.CallbackTest do
  # An optional callback is asked for with its module unloaded first: it is still found
  # (spec/01 §6). Only this test unloads `Cold`, so it can run beside the rest.
  use ExUnit.Case, async: true

  alias Macaw.Base.Callback
  alias Macaw.Base.Test.Cold

  doctest Callback

  # Unloads the module, as a fresh `iex` or test run has it before anything touches it.
  defp cold do
    :code.purge(Cold)
    :code.delete(Cold)
    refute :code.is_loaded(Cold)
  end

  @tag verifies: "callbacks-unloaded"
  test "exported?/3 loads the module first, and raises for one that doesn't exist" do
    cold()
    # The bare check is what the module exists to avoid: it misses the unloaded callback.
    refute function_exported?(Cold, :identity, 2)
    assert Callback.exported?(Cold, :identity, 2)
    assert :code.is_loaded(Cold)

    cold()
    refute Callback.exported?(Cold, :no_such_callback, 1)
    assert :code.is_loaded(Cold)

    assert_raise ArgumentError, fn -> Callback.exported?(NoSuchModule.AtAll, :x, 0) end
  end
end
