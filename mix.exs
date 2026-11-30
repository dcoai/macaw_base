defmodule Macaw.Base.MixProject do
  use Mix.Project

  @source_url "https://github.com/dcoai/macaw_base"
  @version "0.1.0-dev"

  def project do
    [
      app: :macaw_base,
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      # A publish has every vendored family script the reference's current one (spec/00 §2),
      # and is of the clean, pushed release tag (dco-tek/macaw/macaw#190).
      aliases: [
        "hex.publish": [
          "cmd elixir ci/vendored.exs --reference",
          "cmd elixir ci/release_guard.exs #{@version}",
          "hex.publish"
        ]
      ],
      description:
        "What every Macaw package shares: names, closed vocabularies, faults and their " <>
          "formatter, version lines, the canonical encoding and digest, optional callbacks.",
      source_url: @source_url,
      package: package(),
      docs: [
        main: "readme",
        extras: ["README.md", "CHANGELOG.md"],
        source_ref: "v#{@version}",
        logo: "brand/logo/macaw_scarlet.svg",
        assets: %{"brand/logo" => "brand/logo"}
      ]
    ]
  end

  def application, do: [extra_applications: [:logger, :crypto]]

  # `test/support` holds the tests' own types (a version line, a struct with a canonical
  # term, a module with an optional callback), compiled in test only.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Published on Hex from its public home, mirrored from GitLab (dco-tek/macaw/macaw#155).
  defp package do
    [
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Changelog" => "https://hexdocs.pm/macaw_base/changelog.html"
      },
      files: ~w(lib spec mix.exs README.md LICENSE CHANGELOG.md .formatter.exs)
    ]
  end

  # No dependency at runtime (spec/00 §2): every Macaw package depends on this one.
  defp deps do
    [
      {:stream_data, "~> 1.1", only: :test},
      # Docs for Hex; dev only.
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      # Spec, tests and code kept aligned (spec/00 §2); dev/test only.
      {:surfex, "~> 0.13.0", only: [:dev, :test], runtime: false}
    ]
  end
end
