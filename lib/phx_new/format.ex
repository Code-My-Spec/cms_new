defmodule Phx.New.Format do
  @moduledoc false
  # The templates are formatted, but an app's name changes how long the lines
  # it is on are: with a long one `mix format --check-formatted`, the first
  # thing a new app's CI runs, would fail. So each Elixir file is formatted
  # as it is written, with the names in.

  @doc """
  `contents` as `mix format` leaves it when `path` is an Elixir file, else
  unchanged.

  An app's own `mix format` learns from its deps (`import_deps`) which calls
  take no parentheses; there are none yet. So a call written without them
  keeps having none.
  """
  @spec format(iodata(), Path.t()) :: iodata()
  def format(contents, path) do
    if Path.extname(path) in ~w(.ex .exs) do
      source = IO.iodata_to_binary(contents)
      opts = [locals_without_parens: bare_calls(source)]
      # Twice: a very long line can need a second pass to settle.
      once = source |> Code.format_string!(opts) |> IO.iodata_to_binary()
      [Code.format_string!(once, opts), ?\n]
    else
      contents
    end
  end

  defp bare_calls(source) do
    {_ast, calls} =
      source
      |> Code.string_to_quoted!(token_metadata: true)
      |> Macro.prewalk([], fn
        {name, meta, [_ | _] = args} = call, calls when is_atom(name) ->
          if meta[:closing], do: {call, calls}, else: {call, [{name, length(args)} | calls]}

        node, calls ->
          {node, calls}
      end)

    Enum.uniq(calls)
  end
end
