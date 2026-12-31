defmodule Flock.Metrics do
  def snapshot(server), do: Agent.get(server, & &1)
end
