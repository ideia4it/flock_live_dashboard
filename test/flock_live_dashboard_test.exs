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
    assert render_page(mounted) =~ "Encoder · 2"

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
    assert html =~ "Encoder · 3"
    assert html =~ "75.0%"
    assert html =~ "draining"
    Agent.update(server, fn _ -> [%{row | workers: 0, weight: 0, modules: %{}}] end)
    {:noreply, empty} = Page.handle_refresh(refreshed)
    assert render_page(empty) =~ "No visible workers"
  end

  test "a missing server renders a recoverable empty state" do
    {:ok, mounted} = Page.mount(%{}, [], socket())
    assert render_page(mounted) =~ "No coordinators visible"
    assert mounted.assigns.peak == 0
  end
end
