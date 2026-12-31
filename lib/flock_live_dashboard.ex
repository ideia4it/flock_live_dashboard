defmodule FlockLiveDashboard do
  @moduledoc """
  Read-only Flock cluster monitoring for Phoenix LiveDashboard.

  Add the page inside the authenticated dashboard scope:

      live_dashboard "/dashboard",
        additional_pages: [flock: FlockLiveDashboard]

  For a named coordinator, use
  `additional_pages: [flock: {FlockLiveDashboard, server: MyApp.Coordinator}]`.
  The selected dashboard node must run Flock with `Flock.Metrics.snapshot/1`.

  Select a node in the topology to inspect its worker counts by module,
  share of cluster weight and incoming transfers. Details use the same
  snapshot as the overview and update on every dashboard refresh.
  """
  use Phoenix.LiveDashboard.PageBuilder

  @external_resource Path.expand("../assets/flock.svg", __DIR__)
  @logo File.read!(@external_resource)
  @dot_limit 36

  @impl true
  def menu_link(_, _), do: {:ok, "Flock"}

  @impl true
  def mount(_, options, socket) do
    socket =
      assign(socket, flock_server: Keyword.get(options, :server, Flock), expanded_node: nil)

    {:ok, refresh(socket)}
  end

  @impl true
  def handle_refresh(socket), do: {:noreply, refresh(socket)}

  @impl true
  def handle_event("flock_toggle_node", %{"node" => name}, socket) do
    selected =
      if socket.assigns.expanded_node != name, do: visible_node(socket.assigns.rows, name)

    {:noreply, assign(socket, :expanded_node, selected)}
  end

  defp visible_node(rows, name) do
    if Enum.any?(rows, &(&1.status != :unavailable and Atom.to_string(&1.node) == name)), do: name
  end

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
      expanded_node: visible_node(rows, socket.assigns.expanded_node),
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

  defp logo, do: @logo

  defp dots(row, modules) do
    modules
    |> Stream.with_index()
    |> Stream.flat_map(fn {{name, _count}, index} ->
      count = Map.get(row.modules, name, 0)
      List.duplicate({name, rem(index, 6)}, min(count, @dot_limit))
    end)
    |> Enum.take(@dot_limit)
  end

  defp overflow(count), do: max(count - @dot_limit, 0)

  defp share(value, total), do: Float.round(value * 100 / max(total, 1), 1)

  attr(:expanded_node, :string, required: true)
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
        .flock-logo svg{display:block;width:38px;height:34px}
        .flock-map{background-image:radial-gradient(color-mix(in srgb,var(--line) 75%,transparent) .85px,transparent .95px);background-size:15px 15px;border-top:1px solid var(--line);padding:18px 16px 20px;overflow-x:auto}
        .flock-tree{width:max-content;min-width:100%}
        .flock-root,.flock-host{background:var(--surface);border:1px solid var(--line);border-radius:9px;box-shadow:0 2px 4px #32246708}
        .flock-root{width:fit-content;display:flex;align-items:center;gap:10px;padding:8px 16px;position:relative;margin:0 auto 20px;font-size:13px}
        .flock-root svg{color:var(--violet)}
        .flock-root small{display:block}
        .flock-branches{display:flex}
        .flock-branch{flex:1;position:relative;padding:21px 8px 0;min-width:222px}
        .flock-root:after,.flock-branch:before,.flock-branch:after{content:"";position:absolute;left:50%;background:color-mix(in srgb,var(--violet) 50%,var(--line))}
        .flock-root:after{width:1px;height:22px;top:100%}
        .flock-branch:before{height:1px;width:100%;top:0;left:0}
        .flock-branch:first-child:before{left:50%;width:50%}
        .flock-branch:last-child:before{width:50%}
        .flock-branch:only-child:before{display:none}
        .flock-branch:after{width:1px;height:22px;top:0}
        .flock-host{display:block;width:100%;padding:12px 14px;min-height:99px;font:inherit;color:inherit;text-align:left;cursor:pointer}
        .flock-host:disabled{cursor:default}
        .flock-host:enabled:hover,.flock-host[aria-expanded=true]{border-color:var(--violet)}
        .flock-host:focus-visible{outline:2px solid var(--violet);outline-offset:2px}
        .flock-host:enabled .flock-host-foot:after{content:"";width:7px;height:7px;border:solid var(--sub);border-width:0 1.5px 1.5px 0;transform:rotate(45deg);margin:-3px 2px 0 0}
        .flock-host[aria-expanded=true] .flock-host-foot:after{transform:rotate(225deg);margin-top:3px}
        .flock-host-foot span:last-child{margin-left:auto}
        .flock-details{background:var(--surface);border:1px solid var(--line);border-radius:9px;padding:10px 14px;margin-top:6px;font-size:12px}
        .flock-details>div{display:flex;justify-content:space-between;gap:10px;padding:3px 0;overflow-wrap:anywhere}
        .flock-details>div:first-child{border-bottom:1px solid var(--line);margin-bottom:5px;padding-bottom:6px;color:var(--sub)}
        .flock-host-head,.flock-host-foot{display:flex;gap:8px;align-items:center;justify-content:space-between}
        .flock-host-head code{font-weight:600}
        .flock-host-foot{font-size:12px;color:var(--sub)}
        .flock-dots{display:flex;align-items:center;gap:5px;flex-wrap:wrap;min-height:14px;margin:10px 0}
        .flock-dots .flock-dot{width:10px;height:10px;margin:0;border-radius:50%}
        @container (max-width:740px){
          .flock-tree{width:100%}
          .flock-root{margin:0}
          .flock-root:after{left:18px}
          .flock-branches{display:block}
          .flock-branch{padding:12px 0 0 40px;min-width:0}
          .flock-branch:before,.flock-branch:first-child:before,.flock-branch:last-child:before{display:block;left:19px;width:1px;height:100%}
          .flock-branch:last-child:before{height:calc(50% + 6px)}
          .flock-branch:after{left:19px;width:21px;height:1px;top:calc(50% + 6px)}
          .flock-host-head{flex-wrap:wrap}
        }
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
      <div class="flock-top">
        <div class="flock-id">
          <span class="flock-logo">{Phoenix.HTML.raw(logo())}</span>
          <h2>Flock</h2>
          <small>Cluster overview</small>
        </div>
        <time>Updated {@updated}</time>
      </div>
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
            <h3>Cluster topology</h3><small>Select a node for details</small>
          </div>
          <div class="flock-map" role="group" aria-label="Worker placement by coordinator">
            <div class="flock-tree">
              <div class="flock-root">
                <svg
                  width="26"
                  height="26"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                  stroke-width="1.6"
                  fill="none"
                  aria-hidden="true"
                >
                  <ellipse cx="12" cy="5" rx="8" ry="3" />
                  <path d="M4 5v14a8 3 0 0 0 16 0V5M4 12a8 3 0 0 0 16 0" />
                </svg>
                <div><strong>PostgreSQL</strong><small>Advisory locks</small></div>
              </div>
              <div class="flock-branches">
                <div :for={row <- @rows} class="flock-branch">
                  <button
                    type="button"
                    class="flock-host"
                    disabled={row.status == :unavailable}
                    phx-click="flock_toggle_node"
                    phx-value-node={row.node}
                    aria-expanded={
                      to_string(
                        @expanded_node == Atom.to_string(row.node) and row.status != :unavailable
                      )
                    }
                  >
                    <span class="flock-host-head">
                      <code>{row.node}</code>
                      <span class="flock-health" data-state={row.status}>{row.status}</span>
                    </span>
                    <%= if row.status == :unavailable do %>
                      <small>Worker counts unavailable</small>
                    <% else %>
                      <span class="flock-dots" aria-hidden="true">
                        <i
                          :for={{name, color} <- dots(row, @modules)}
                          class="flock-dot"
                          data-color={color}
                          title={inspect(name)}
                        ></i>
                        <small :if={overflow(row.workers) > 0}>+{overflow(row.workers)}</small>
                      </span>
                      <span class="flock-host-foot">
                        <span>{row.workers} workers</span><span>Weight {row.weight}</span>
                      </span>
                    <% end %>
                  </button>
                  <div
                    :if={@expanded_node == Atom.to_string(row.node) and row.status != :unavailable}
                    class="flock-details"
                    role="region"
                    aria-label={"Worker details for #{row.node}"}
                  >
                    <div>
                      <span>Cluster weight</span><strong>{share(row.weight, @weight)}%</strong>
                    </div>
                    <div
                      :for={{{name, _total}, index} <- Enum.with_index(@modules)}
                      :if={Map.has_key?(row.modules, name)}
                    >
                      <span><i class="flock-dot" data-color={rem(index, 6)}></i>{inspect(name)}</span>
                      <strong>{row.modules[name]}</strong>
                    </div>
                    <div><span>Incoming transfers</span><strong>{row.incoming}</strong></div>
                  </div>
                </div>
              </div>
            </div>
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
