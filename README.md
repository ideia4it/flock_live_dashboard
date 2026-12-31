<p align="center"><img src="assets/flock.svg" width="112" alt="Flock origami bird"></p>

# Flock LiveDashboard

[![Hex version](https://img.shields.io/hexpm/v/flock_live_dashboard.svg)](https://hex.pm/packages/flock_live_dashboard)
[![HexDocs](https://img.shields.io/badge/HexDocs-documentation-6942d6)](https://hexdocs.pm/flock_live_dashboard/)
[![CI](https://github.com/ideia4it/flock_live_dashboard/actions/workflows/ci.yml/badge.svg)](https://github.com/ideia4it/flock_live_dashboard/actions/workflows/ci.yml)
![Coverage gate](https://img.shields.io/badge/coverage%20gate-100%25-268657)
[![MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/ideia4it/flock_live_dashboard/blob/main/LICENSE)

A read-only Phoenix LiveDashboard page for [Flock](https://github.com/ideia4it/flock). See which nodes are ready, where workers are running and how much declared weight each node carries. The standard dashboard refresh interval controls polling.

![Phoenix LiveDashboard showing Flock on three local BEAM nodes with nine workers each](assets/dashboard.png)

Captured from a running Phoenix LiveDashboard with three local BEAM nodes, PostgreSQL 18 and 27 sample GenServers. Each node runs nine workers. The expanded third node carries 45 of the 135 weight units, including the only Recovery worker. [View the mobile layout](assets/dashboard-mobile.png).

## Installation

The selected application node must provide `Flock.Metrics.snapshot/1`. The page uses the existing BEAM connection and opens no database connections. Add both packages to your Phoenix project in `mix.exs` and run `mix deps.get`.

```elixir
defp deps do
  [
    {:flock_otp, "~> 0.1.0"},
    {:flock_live_dashboard, "~> 0.1.0"}
  ]
end
```

Use Phoenix LiveDashboard 0.9.1 or later in the 0.9 series. Add the page to your **existing authenticated** dashboard route:

```elixir
live_dashboard "/dashboard",
  additional_pages: [flock: FlockLiveDashboard]
```

For a named coordinator:

```elixir
live_dashboard "/dashboard",
  additional_pages: [flock: {FlockLiveDashboard, server: MyApp.Coordinator}]
```

Start the application and open **Flock** in LiveDashboard. Changing the selected node changes the vantage point. Keep the route private because node and module names describe your infrastructure.

## Reading the page

- **Workers** counts active owners. Replicated declarations do not inflate this number.
- **Ready nodes** counts distinct visible BEAM nodes with a ready coordinator. A draining coordinator stays visible.
- **Total weight** sums declared worker weights. It estimates relative load rather than measuring CPU or memory.
- **Incoming transfers** counts staged handoffs waiting to complete.
- **Cluster topology** shows the shared PostgreSQL lock service and the visible coordinators. Each colored dot represents one worker. Hover over a dot to see its module. Each node shows up to 36 dots and a count for the rest. The lines represent logical coordination. They do not measure network links or database health.
- **Node details** open when you select a node card with a click, tap or keyboard. Compare module counts, the node's share of cluster weight and incoming transfers. Details follow each refresh without extra queries. Select the card again to close it. If the node disappears or becomes unavailable, the panel closes automatically.
- **Worker distribution** groups each coordinator's active workers by their child start module. The busiest row fills its bar. Share uses the cluster worker total as its denominator.
- **Worker types** gives exact module counts per coordinator. The page never requests keys, PIDs, child arguments or snapshots of worker state.

A coordinator that times out appears as unavailable. Totals then reflect responding members only. Disconnected BEAM nodes are invisible. If the selected node cannot supply metrics, the next refresh retries. This page shows current state. For history, attach a Telemetry reporter to the [Flock events](https://hexdocs.pm/flock_otp/telemetry.html).

## Development

Use Elixir 1.18 and OTP 27. The standalone tests exercise the real page callbacks and HEEx against controlled metrics.

```sh
mix deps.get --check-locked
mix format --migrate --check-formatted
mix compile --warnings-as-errors
mix credo --strict
mix test --cover --warnings-as-errors
mix docs --warnings-as-errors
mix hex.build
```

Released under the MIT license.
