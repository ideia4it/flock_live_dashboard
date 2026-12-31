defmodule FlockLiveDashboard.MixProject do
  use Mix.Project

  def project do
    [
      app: :flock_live_dashboard,
      version: "0.1.0",
      elixir: "~> 1.17",
      description: "Cluster visibility for Flock inside Phoenix LiveDashboard",
      docs: [main: "readme", extras: ["README.md"], assets: %{"assets" => "assets"}],
      source_url: "https://github.com/ideia4it/flock_live_dashboard",
      package: [
        files: ~w(lib mix.exs .formatter.exs README.md LICENSE assets),
        licenses: ["MIT"],
        links: %{"GitHub" => "https://github.com/ideia4it/flock_live_dashboard"}
      ],
      test_coverage: [summary: [threshold: 100]],
      deps: [
        {:phoenix_live_dashboard, "~> 0.9.1"},
        {:jason, "~> 1.4"},
        {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
        {:ex_doc, "~> 0.38", only: :dev, runtime: false}
      ]
    ]
  end
end
