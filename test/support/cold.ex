defmodule Macaw.Base.Test.Cold.Behaviour do
  @moduledoc false
  # A behavior with an optional callback, for the test that asks for it with its
  # implementing module unloaded (spec/01 §6).
  @callback required() :: :ok
  @callback identity(term(), term()) :: term()
  @optional_callbacks identity: 2
end

defmodule Macaw.Base.Test.Cold do
  @moduledoc false
  # Only the callback test touches this module, and it unloads it first, so the test can
  # run beside the rest.
  @behaviour Macaw.Base.Test.Cold.Behaviour

  @impl true
  def required, do: :ok

  @impl true
  def identity(value, _context), do: value
end
