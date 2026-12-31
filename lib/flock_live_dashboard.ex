defmodule FlockLiveDashboard do
  @moduledoc """
  Read-only Flock cluster monitoring for Phoenix LiveDashboard.

  Add the page inside the authenticated dashboard scope:

      live_dashboard "/dashboard",
        additional_pages: [flock: FlockLiveDashboard]

  For a named coordinator, use
  `additional_pages: [flock: {FlockLiveDashboard, server: MyApp.Coordinator}]`.
  The selected dashboard node must run Flock with `Flock.Metrics.snapshot/1`.
  """
  use Phoenix.LiveDashboard.PageBuilder

  @impl true
  def menu_link(_, _), do: {:ok, "Flock"}

  @impl true
  def mount(_, options, socket) do
    socket = assign(socket, :flock_server, Keyword.get(options, :server, Flock))
    {:ok, refresh(socket)}
  end

  @impl true
  def handle_refresh(socket), do: {:noreply, refresh(socket)}

  defp refresh(socket) do
    rows = snapshot(socket.assigns.page.node, socket.assigns.flock_server)
    available = Enum.reject(rows, &(&1.status == :unavailable))

    modules =
      Enum.reduce(available, %{}, fn row, totals ->
        Map.merge(totals, row.modules, fn _, count, current -> current + count end)
      end)
      |> Enum.sort_by(fn {name, count} -> {-count, name} end)

    assign(socket,
      rows: rows,
      modules: modules,
      ready: rows |> Enum.filter(&(&1.status == :ready)) |> node_count(),
      nodes: node_count(rows),
      peak: available |> Enum.map(& &1.workers) |> Enum.max(fn -> 0 end),
      partial: length(available) != length(rows),
      workers: total(available, :workers),
      weight: total(available, :weight),
      incoming: total(available, :incoming),
      updated: Calendar.strftime(DateTime.utc_now(), "%H:%M:%S UTC")
    )
  end

  defp node_count(rows), do: rows |> Enum.map(& &1.node) |> Enum.uniq() |> length()

  defp total(rows, field),
    do: Enum.reduce(rows, 0, fn row, sum -> sum + Map.fetch!(row, field) end)

  defp snapshot(selected, server) do
    :erpc.call(selected, Flock.Metrics, :snapshot, [server], 2000)
  catch
    kind, _ when kind in [:error, :exit] -> []
  end

  defp share(value, total), do: Float.round(value * 100 / max(total, 1), 1)

  attr(:rows, :list, required: true)
  attr(:modules, :list, required: true)
  attr(:partial, :boolean, required: true)
  attr(:updated, :string, required: true)
  attr(:ready, :integer, required: true)
  attr(:workers, :integer, required: true)
  attr(:nodes, :integer, required: true)
  attr(:weight, :integer, required: true)
  attr(:peak, :integer, required: true)
  attr(:incoming, :integer, required: true)
  attr(:csp_nonces, :map, required: true)

  @impl true
  def render(assigns) do
    ~H"""
    <section class="flock-page" aria-label="Flock cluster">
      <style nonce={@csp_nonces[:style]}>
        .flock-page{--line:var(--border,#e1e4ec);--ink:var(--foreground,#202538);--sub:var(--muted-foreground,#697084);--surface:var(--card,#fff);--violet:var(--chart-1,#6654cc);--green:var(--success,#087f70);font:14px/1.5 var(--font-sans,system-ui,sans-serif);color:var(--ink);font-variant-numeric:tabular-nums;container-type:inline-size}
        .flock-page *{box-sizing:border-box}
        .flock-top,.flock-heading,.flock-id,.flock-health,.flock-legend{display:flex;align-items:center;gap:9px}
        .flock-top,.flock-heading{justify-content:space-between;flex-wrap:wrap}
        .flock-top{margin-bottom:18px}
        .flock-page h2,.flock-page h3{margin:0;font-weight:650;letter-spacing:-.025em;color:inherit}
        .flock-page h2{font-size:23px}.flock-page h3{font-size:16px}
        .flock-page small,.flock-page time,.flock-page th{color:var(--sub);font-size:12px;font-weight:500}
        .flock-page time{font-variant-numeric:tabular-nums}
        .flock-panel,.flock-summary{border:1px solid var(--line);border-radius:var(--radius,12px);margin-bottom:14px;background:var(--surface);overflow:hidden}
        .flock-summary{display:grid;grid-template-columns:repeat(4,1fr);padding:16px 0}
        .flock-summary>div{padding:0 18px;border-left:1px solid var(--line)}
        .flock-summary>div:first-child{border:none}
        .flock-summary strong{display:block;font-size:27px;font-weight:620;letter-spacing:-.04em;margin-top:3px}
        .flock-summary em{font-size:17px;color:var(--sub);font-style:normal;font-weight:400}
        .flock-heading{padding:16px 18px}
        .flock-scroll{overflow-x:auto}
        .flock-page table{width:100%;border-collapse:collapse;margin:0;white-space:nowrap;color:inherit;font-size:13px}
        .flock-page td,.flock-page th{text-align:right;padding:11px 15px;border-top:1px solid var(--line)}
        .flock-page td:first-child,.flock-page th:first-child{text-align:left;padding-left:18px}
        .flock-page code{font:12px var(--font-mono,monospace);color:inherit;background:none;padding:0}
        .flock-health{font-size:12px;gap:6px;text-transform:capitalize;color:var(--warning,#a36215)}
        .flock-health[data-state=ready]{color:var(--green)}
        .flock-health:before,.flock-dot{content:"";display:inline-block;width:8px;height:8px;border-radius:50%;background:currentColor}
        .flock-page .flock-label{text-align:left}
        .flock-track{height:12px;display:flex;gap:2px;min-width:120px;overflow:hidden;background:var(--muted,#eff1f7);border-radius:4px}
        .flock-track span,.flock-dot{background:var(--violet)}
        .flock-page [data-color="1"]{background:var(--chart-2,#19a596)}
        .flock-page [data-color="2"]{background:var(--chart-3,#e9a440)}
        .flock-page [data-color="3"]{background:var(--chart-4,#4e8ad9)}
        .flock-page [data-color="4"]{background:var(--chart-5,#d97591)}
        .flock-page [data-color="5"]{background:var(--chart-6,#8091a5)}
        .flock-legend{flex-wrap:wrap;gap:8px 17px;padding:13px 18px;border-top:1px solid var(--line);color:var(--sub);font-size:12px}
        .flock-dot{margin-right:6px;border-radius:2px}
        .flock-note{padding:14px 18px;border:1px solid var(--line);border-radius:10px;margin-bottom:14px}
        @container (max-width:520px){.flock-summary{grid-template-columns:1fr 1fr;row-gap:15px}.flock-summary>div:nth-child(3){border:none}.flock-page td,.flock-page th{padding:10px}.flock-summary strong{font-size:23px}}
        @container (max-width:600px){
          .flock-page .flock-distribution thead{display:none}
          .flock-page .flock-distribution tr{display:grid;grid-template-columns:auto auto 1fr;align-items:center;padding:12px 16px;gap:6px;border-top:1px solid var(--line)}
          .flock-page .flock-distribution td{padding:0;border:none;text-align:left}
          .flock-distribution td:first-child{grid-column:1/3}
          .flock-distribution td:nth-child(2){justify-self:end}
          .flock-distribution td:nth-child(3):not([colspan]):after{content:" workers"}
          .flock-distribution td:nth-child(4){grid-column:1/-1;grid-row:2;width:100%!important}
          .flock-distribution td:last-child{justify-self:end}
          .flock-distribution td:last-child:not([colspan]):after{content:" weight"}
        }
      </style>
      <header class="flock-top">
        <div class="flock-id">
          <svg width="34" height="34" viewBox="0 0 36 36" aria-hidden="true">
            <path fill="var(--violet)" d="M1 7 16 13 32 3 22 24 14 30Z" />
            <path fill="var(--surface)" opacity=".45" d="M1 7 19 18 32 3 16 13Z" />
            <path fill="var(--ink)" opacity=".52" d="M14 30 19 18 22 24Z" />
            <path fill="var(--violet)" d="M21 23 29 14 35 16 29 17Z" />
          </svg>
          <h2>Flock</h2>
          <small>Cluster overview</small>
        </div>
        <time>Updated {@updated}</time>
      </header>
      <div :if={@rows == []} class="flock-note" role="status">
        No coordinators visible. Check Flock, the selected node and the configured server.
      </div>
      <div :if={@partial} class="flock-note" role="status">
        Partial snapshot. Totals exclude unavailable coordinators.
      </div>
      <div :if={@rows != []}>
        <div class="flock-summary">
          <div><small>Workers</small><strong>{@workers}</strong></div>
          <div><small>Ready nodes</small><strong>{@ready}<em> / {@nodes}</em></strong></div>
          <div><small>Total weight</small><strong>{@weight}</strong></div>
          <div><small>Incoming transfers</small><strong>{@incoming}</strong></div>
        </div>
        <div class="flock-panel">
          <div class="flock-heading">
            <h3>Worker distribution</h3><small>Bars scaled to busiest node</small>
          </div>
          <div class="flock-scroll">
            <table class="flock-distribution" aria-label="Worker distribution by node">
              <thead>
                <tr>
                  <th>Node</th><th class="flock-label">Status</th><th>Workers</th><th class="flock-label">
                    Distribution
                  </th><th>Share</th><th>Weight</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={row <- @rows}>
                  <td><code>{row.node}</code></td>
                  <td><span class="flock-health" data-state={row.status}>{row.status}</span></td>
                  <td :if={row.status == :unavailable} colspan="4">—</td>
                  <%= if row.status != :unavailable do %>
                    <td><b>{row.workers}</b></td>
                    <td style="width:32%">
                      <div class="flock-track">
                        <span
                          :for={{{name, _}, index} <- Enum.with_index(@modules)}
                          :if={Map.has_key?(row.modules, name)}
                          data-color={rem(index, 6)}
                          style={"width: #{share(row.modules[name], @peak)}%"}
                          title={"#{inspect(name)} · #{row.modules[name]}"}
                        ></span>
                      </div>
                    </td>
                    <td>{share(row.workers, @workers)}%</td><td>{row.weight}</td>
                  <% end %>
                </tr>
              </tbody>
            </table>
          </div>
          <div class="flock-legend">
            <span :for={{{name, count}, index} <- Enum.with_index(@modules)}><i
              class="flock-dot"
              data-color={rem(index, 6)}
            ></i>{inspect(name)} · {count}</span>
          </div>
        </div>
        <div class="flock-panel">
          <div class="flock-heading">
            <h3>Worker types</h3><small>Instances per node</small>
          </div>
          <div class="flock-scroll">
            <table aria-label="Worker types">
              <thead>
                <tr>
                  <th>Module</th><th :for={row <- @rows}>{row.node}</th><th>Total</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={{name, count} <- @modules}>
                  <td><code>{inspect(name)}</code></td>
                  <td :for={row <- @rows}>
                    {if row.status == :unavailable, do: "—", else: Map.get(row.modules, name, 0)}
                  </td>
                  <td><b>{count}</b></td>
                </tr>
              </tbody>
            </table>
          </div>
          <div :if={@modules == []} class="flock-legend">No visible workers.</div>
        </div>
      </div>
    </section>
    """
  end
end
