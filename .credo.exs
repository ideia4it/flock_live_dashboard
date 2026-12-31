%{
  configs: [
    %{
      name: "default",
      files: %{included: ["mix.exs", "lib/", "test/", "config/", "examples/", "bench/", "credo/"]},
      requires: ["credo/one_module_per_file.ex"],
      checks: %{extra: [{Flock.Credo.Check.Readability.OneModulePerFile}]}
    }
  ]
}
