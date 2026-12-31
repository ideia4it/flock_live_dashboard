defmodule FlockLiveDashboardTest do
  use ExUnit.Case
  alias FlockLiveDashboard, as: Page
  alias Phoenix.HTML.Safe

  defp socket,
    do: %Phoenix.LiveView.Socket{
      assigns: %{__changed__: %{}, csp_nonces: %{style: nil}, page: %{node: node()}}
    }

  defp render_page(socket) do
    Page.render(socket.assigns) |> Safe.to_iodata() |> IO.iodata_to_binary()
  end

  test "a refresh updates module counts and marks incomplete snapshots" do
    row = %{
      node: :one@local,
      workers: 3,
      weight: 11,
      status: :ready,
      incoming: 1,
      modules: %{Encoder => 2, Recovery => 1}
    }

    {:ok, server} = Agent.start_link(fn -> [row] end)
    assert {:ok, []} = Page.init([])
    assert Page.__page_live__(:refresher?)
    assert Enum.all?(Page.__components__().render.attrs, & &1.required)
    assert {:ok, "Flock"} = Page.menu_link([], %{})
    {:ok, mounted} = Page.mount(%{}, [server: server], socket())
    assert mounted.assigns.weight == 11
    assert mounted.assigns.incoming == 1
    html = render_page(mounted)
    assert html =~ "Encoder · 2"
    assert html =~ "Cluster topology"
    assert html =~ "Advisory locks"
    assert length(Regex.scan(~r/title="Encoder"/, html)) == 2
    assert length(Regex.scan(~r/title="Recovery"/, html)) == 1

    Agent.update(server, fn _ ->
      [
        row,
        %{
          row
          | node: :two@local,
            status: :draining,
            workers: 1,
            weight: 3,
            modules: %{Encoder => 1}
        },
        %{node: :three@local, status: :unavailable}
      ]
    end)

    {:noreply, refreshed} = Page.handle_refresh(mounted)
    assert refreshed.assigns.workers == 4
    assert refreshed.assigns.ready == 1
    html = render_page(refreshed)
    assert html =~ "Partial snapshot"
    assert html =~ "Worker counts unavailable"
    assert html =~ "Encoder · 3"
    assert html =~ "75.0%"
    assert html =~ "draining"
    Agent.update(server, fn _ -> [%{row | workers: 0, weight: 0, modules: %{}}] end)
    {:noreply, empty} = Page.handle_refresh(refreshed)
    assert render_page(empty) =~ "No visible workers"
  end

  defp toggle_node(socket, name) do
    {:noreply, updated} = Page.handle_event("flock_toggle_node", %{"node" => name}, socket)
    updated
  end

  test "node details follow the selected node across refreshes and clear on departure" do
    first = %{
      node: :one@local,
      workers: 2,
      weight: 6,
      status: :ready,
      incoming: 1,
      modules: %{Encoder => 2}
    }

    second = %{first | node: :two@local, weight: 2, incoming: 0, modules: %{Recovery => 2}}
    {:ok, server} = Agent.start_link(fn -> [first, second] end)
    {:ok, mounted} = Page.mount(%{}, [server: server], socket())
    refute render_page(mounted) =~ "Worker details for"
    opened = toggle_node(mounted, "one@local")
    html = render_page(opened)
    assert html =~ ~s(aria-expanded="true")
    assert html =~ "Worker details for one@local"
    assert html =~ "75.0%"
    assert html =~ ~r/Incoming transfers<\/span>\s*<strong>1/
    refute html =~ "Worker details for two@local"

    Agent.update(server, fn _ -> [second, %{first | weight: 2, incoming: 0}] end)
    {:noreply, refreshed} = Page.handle_refresh(opened)
    assert render_page(refreshed) =~ ~r/Cluster weight<\/span>\s*<strong>50.0%/
    assert render_page(refreshed) =~ "Worker details for one@local"
    switched = toggle_node(refreshed, "two@local")
    assert render_page(switched) =~ "Worker details for two@local"
    refute render_page(switched) =~ "Worker details for one@local"
    assert toggle_node(switched, "two@local").assigns.expanded_node == nil

    Agent.update(server, fn _ -> [first, %{node: :two@local, status: :unavailable}] end)
    {:noreply, partial} = Page.handle_refresh(switched)
    assert partial.assigns.expanded_node == nil
    assert toggle_node(partial, "two@local").assigns.expanded_node == nil
    assert toggle_node(partial, "unknown").assigns.expanded_node == nil
    Agent.update(server, fn _ -> [] end)
    {:noreply, empty} = Page.handle_refresh(opened)
    assert empty.assigns.expanded_node == nil
  end

  test "a missing server renders a recoverable empty state" do
    {:ok, mounted} = Page.mount(%{}, [], socket())
    assert render_page(mounted) =~ "No coordinators visible"
    assert mounted.assigns.peak == 0
  end

  test "large groups cap the number of dots but preserve exact counts" do
    row = %{
      node: :one@local,
      workers: 5000,
      weight: 5000,
      status: :ready,
      incoming: 0,
      modules: %{Encoder => 5000}
    }

    {:ok, server} = Agent.start_link(fn -> [row] end)
    {:ok, mounted} = Page.mount(%{}, [server: server], socket())
    html = render_page(mounted)
    assert html =~ "5000 workers"
    assert length(Regex.scan(~r/title="Encoder"/, html)) == 36
    assert html =~ "+4964"
  end
end
