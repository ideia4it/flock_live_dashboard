defmodule Flock.Credo.Check.Readability.OneModulePerFile do
  use Credo.Check,
    category: :readability,
    base_priority: :high,
    explanations: [check: "Define each module in its own file, including nested modules."]

  @impl true
  def run(source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    modules =
      for {:defmodule, metadata, [name, _]} <- Macro.prewalker(Credo.SourceFile.ast(source_file)),
          do: {metadata[:line], Macro.to_string(name)}

    modules
    |> Enum.drop(1)
    |> Enum.map(fn {line, name} ->
      format_issue(issue_meta,
        message: "Move #{name} to its own file. Only one module per file is allowed.",
        line_no: line,
        trigger: "defmodule"
      )
    end)
  end
end
