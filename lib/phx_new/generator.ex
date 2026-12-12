defmodule Phx.New.Generator do
  @moduledoc false
  import Mix.Generator
  alias Phx.New.{Project}

  @phoenix Path.expand("../..", __DIR__)
  @phoenix_version Version.parse!(Mix.Project.config()[:version])

  @callback prepare_project(Project.t()) :: Project.t()
  @callback generate(Project.t()) :: Project.t()

  defmacro __using__(_env) do
    quote do
      @behaviour unquote(__MODULE__)
      import Mix.Generator
      import unquote(__MODULE__)
      Module.register_attribute(__MODULE__, :templates, accumulate: true)
      @before_compile unquote(__MODULE__)
    end
  end

  defmacro __before_compile__(env) do
    root = Path.expand("../../templates", __DIR__)

    templates_ast =
      for {name, mappings} <- Module.get_attribute(env.module, :templates) do
        for {format, _proj_location, files} <- mappings,
            format != :keep,
            {source, _target} <- files,
            source = to_string(source) do
          path = Path.join(root, source)

          if format in [:config, :prod_config, :eex] do
            compiled = EEx.compile_file(path)

            quote do
              @external_resource unquote(path)
              @file unquote(path)
              def render(unquote(name), unquote(source), var!(assigns))
                  when is_list(var!(assigns)) do
                var!(maybe_heex_attr_gettext) = &unquote(__MODULE__).maybe_heex_attr_gettext/2
                _ = var!(maybe_heex_attr_gettext)
                var!(maybe_eex_gettext) = &unquote(__MODULE__).maybe_eex_gettext/2
                _ = var!(maybe_eex_gettext)
                unquote(compiled)
              end
            end
          else
            quote do
              @external_resource unquote(path)
              def render(unquote(name), unquote(source), _assigns), do: unquote(File.read!(path))
            end
          end
        end
      end

    quote do
      unquote(templates_ast)
      def template_files(name), do: Keyword.fetch!(@templates, name)
    end
  end

  defmacro template(name, mappings) do
    quote do
      @templates {unquote(name), unquote(mappings)}
    end
  end

  def copy_from(%Project{} = project, mod, name) when is_atom(name) do
    mapping = mod.template_files(name)

    for {format, project_location, files} <- mapping,
        {source, target_path} <- files,
        source = to_string(source) do
      target = Project.join_path(project, project_location, target_path)

      case format do
        :keep ->
          File.mkdir_p!(target)

        :text ->
          create_file(target, mod.render(name, source, project.binding))

        :config ->
          contents = mod.render(name, source, project.binding)
          config_inject(Path.dirname(target), Path.basename(target), contents)

        :prod_config ->
          contents = mod.render(name, source, project.binding)
          prod_only_config_inject(Path.dirname(target), Path.basename(target), contents)

        :eex ->
          contents = mod.render(name, source, project.binding)
          create_file(target, contents)
      end
    end
  end

  parent_rules = Path.join(@phoenix, "../usage-rules")
  # those are copied before publishing to Hex
  copied_rules = Path.expand("../../templates/phoenix-usage-rules", __DIR__)

  @usage_rules_path if(File.exists?(parent_rules), do: parent_rules, else: copied_rules)

  @rules_files Map.new(File.ls!(@usage_rules_path), fn file ->
                 content = File.read!(Path.join(@usage_rules_path, file))
                 {file, String.trim_trailing(content)}
               end)

  @new_project_rules_files Map.new(
                             File.ls!(Path.expand("../../templates/usage-rules", __DIR__)),
                             fn file ->
                               base_path = Path.expand("../../templates/usage-rules", __DIR__)
                               content = File.read!(Path.join(base_path, file))
                               {file, String.trim_trailing(content)}
                             end
                           )

  def generate_agents_md(%Project{} = project) do
    if project.binding[:agents_md] do
      content =
        [
          # rules specific to new apps
          @new_project_rules_files["project.md"],
          @new_project_rules_files["phoenix.md"],
          # --no-assets is equivalent to --no-tailwind && --no-esbuild;
          # we check for both here
          project.binding[:javascript] && project.binding[:css] &&
            @new_project_rules_files["assets.md"],
          # generic usage rules
          "\n<!-- usage-rules-start -->",
          [
            "<!-- phoenix:elixir-start -->\n",
            @rules_files["elixir.md"],
            "\n<!-- phoenix:elixir-end -->"
          ],
          [
            "<!-- phoenix:phoenix-start -->\n",
            @rules_files["phoenix.md"],
            "\n<!-- phoenix:phoenix-end -->"
          ],
          project.binding[:ecto] &&
            [
              "<!-- phoenix:ecto-start -->\n",
              @rules_files["ecto.md"],
              "\n<!-- phoenix:ecto-end -->"
            ],
          project.binding[:html] &&
            [
              "<!-- phoenix:html-start -->\n",
              @rules_files["html.md"],
              "\n<!-- phoenix:html-end -->"
            ],
          project.binding[:live] &&
            [
              "<!-- phoenix:liveview-start -->\n",
              @rules_files["liveview.md"],
              "\n<!-- phoenix:liveview-end -->"
            ],
          "<!-- usage-rules-end -->",
          project.binding[:html] && journey_rules(project)
        ]
        |> Enum.reject(fn part -> part == nil or part == false end)
        |> Enum.intersperse("\n\n")

      File.write!(Path.join(project.project_path, "AGENTS.md"), content)
    end
  end

  # Seen in a drill: journey tests written over a plain conn pass, and the demo
  # that is meant to show the journey to its owner records nothing.
  defp journey_rules(project) do
    """
    ## Journey tests

    A journey (`.code_my_spec/journeys/<slug>.yml`) is tested as a person walks it, in a real browser:

    - One file a journey, `test/journeys/<slug>_test.exs`, with `use PhoenixTest.Playwright.Case, async: false` and `@moduletag journey: "<slug>"`. Never test a journey over a plain `conn`: nothing is seen, so nothing is recorded.
    - One test a stage, named `"<slug>: stage N - <the stage's name>"`. Wrap what the stage does in `#{project.binding[:test_namespace]}.JourneyTestStage.stage(session, "<the stage's name>", fn session -> ... end)`: a failure then names its stage, and a demo shows the stage's caption.
    - `just demo <dir>` runs the suite with video on and leaves each browser test's recording in `<dir>`. A journey is approved on that recording, so a journey with no browser test has no demo and is sent back.
    - Playwright's browsers are installed once a machine: `npx playwright install chromium` in `assets/`.
    - With the browser driver, a link is clicked as `click_link(session, "Contacts")`; to match its text exactly, name no selector: `PhoenixTest.Playwright.click_link(session, nil, "Contacts", exact: true)`. `click_link(session, "Contacts", exact: true)` raises. The same holds for `click_button`: `click_button(session, "Mark done")` works, and `click_button(session, "Mark done", exact: false)` raises. `select/3` takes the option's text and the field's label (`select(session, "Lead", from: "Stage")`) and no `exact_option:`.
    - A journey test waits for the page, never reads it once. Check what a person sees only with `assert_has` and `refute_has` (for any text on the page: `assert_has(session, "body", text: "Rye Bakery")`): they keep looking until it is there, or fail after a few seconds. Never read the page's text yourself (`evaluate`, `innerText`) and never write your own helper that does: a page that has not caught up yet fails it, and the builder may not change your test.
    - After any click that changes the page or saves a form, `assert_has` something only the new state shows (its heading, the saved row) before the next fill or click. Never click the link to the page you are already on.
    - A field is found by its label's exact words (`fill_in(session, "Name", with: ...)`, `select(session, "Lead", from: "Stage")`), and a button by its own words. Where a page has several of the same button, scope to the row with `within/3`.
    - A live page takes a moment to connect, and a form filled before it has is lost. Put a form's fields and button inside `<fieldset disabled={!connected?(@socket)} class="contents">`, so a person, or a test, can only fill it once it will be kept. After a click that changes the page, assert something of the new page before acting on it.

    ## Words on the page

    - A button or link names what it acts on: "Add contact", "Save deal", "Delete note", never a bare "Add", "Save" or "Delete". Someone using a screen reader, and a test, tell two buttons apart by their names.
    - An empty list says so in words, for example "No contacts yet".
    - The address of something that is not there (deleted, or never made) shows a page that says so in words, such as "Contact not found", never the framework's error page.
    """
  end

  def config_inject(path, file, to_inject) do
    file = Path.join(path, file)

    contents =
      case File.read(file) do
        {:ok, bin} -> bin
        {:error, _} -> "import Config\n"
      end

    case :binary.split(contents, "import Config") do
      [left, right] ->
        write_formatted!(file, [left, to_inject, right])

      [_] ->
        Mix.raise(~s[Could not find "import Config" in #{inspect(file)}])
    end
  end

  def prod_only_config_inject(path, file, to_inject) do
    file = Path.join(path, file)

    contents =
      case File.read(file) do
        {:ok, bin} ->
          bin

        {:error, _} ->
          """
          import Config

          if config_env() == :prod do
          end
          """
      end

    case :binary.split(contents, "if config_env() == :prod do") do
      [left, right] ->
        write_formatted!(file, [left, "if config_env() == :prod do\n", to_inject, right])

      [_] ->
        Mix.raise(~s[Could not find "if config_env() == :prod do" in #{inspect(file)}])
    end
  end

  defp write_formatted!(file, contents) do
    formatted = contents |> IO.iodata_to_binary() |> Code.format_string!()
    File.mkdir_p!(Path.dirname(file))
    File.write!(file, [formatted, ?\n])
  end

  def inject_umbrella_config_defaults(project) do
    unless File.exists?(Project.join_path(project, :project, "config/dev.exs")) do
      path = Project.join_path(project, :project, "config/config.exs")

      extra =
        Phx.New.Umbrella.render(:new, "phx_umbrella/config/extra_config.exs.eex", project.binding)

      File.write(path, [File.read!(path), extra])
    end
  end

  def in_umbrella?(app_path) do
    umbrella = Path.expand(Path.join([app_path, "..", ".."]))
    mix_path = Path.join(umbrella, "mix.exs")
    apps_path = Path.join(umbrella, "apps")

    File.exists?(mix_path) && File.exists?(apps_path)
  end

  def put_binding(%Project{opts: opts} = project) do
    db = Keyword.get(opts, :database, "postgres")
    web_adapter = Keyword.get(opts, :adapter, "bandit")
    ecto = Keyword.get(opts, :ecto, true)
    html = Keyword.get(opts, :html, true)
    live = html && Keyword.get(opts, :live, true)
    dashboard = Keyword.get(opts, :dashboard, true)
    gettext = Keyword.get(opts, :gettext, true)
    assets = Keyword.get(opts, :assets, true)
    esbuild = Keyword.get(opts, :esbuild, assets)
    tailwind = Keyword.get(opts, :tailwind, assets)
    mailer = Keyword.get(opts, :mailer, true)
    dev = Keyword.get(opts, :dev, false)
    from_elixir_install = Keyword.get(opts, :from_elixir_install, false)
    phoenix_path = phoenix_path(project, dev, false)
    phoenix_path_umbrella_root = phoenix_path(project, dev, true)
    agents_md = Keyword.get(opts, :agents_md, true)

    # detect if we're inside a docker env, but if we're in github actions,
    # we want to treat it like regular env for end-user testing purposes
    inside_docker_env? =
      Keyword.get_lazy(opts, :inside_docker_env, fn ->
        if System.get_env("PHX_CI") do
          false
        else
          File.exists?("/.dockerenv")
        end
      end)

    # We lowercase the database name because according to the
    # SQL spec, they are case insensitive unless quoted, which
    # means creating a database like FoO is the same as foo in
    # some storages.
    {adapter_app, adapter_module, adapter_config} =
      get_ecto_adapter(db, String.downcase(project.app), project.app_mod)

    {web_adapter_app, web_adapter_vsn, web_adapter_module, web_adapter_docs} =
      get_web_adapter(web_adapter)

    pubsub_server = get_pubsub_server(project.app_mod)

    adapter_config =
      case Keyword.fetch(opts, :binary_id) do
        {:ok, value} -> Keyword.put_new(adapter_config, :binary_id, value)
        :error -> adapter_config
      end

    binding = [
      app_name: project.app,
      app_module: inspect(project.app_mod),
      root_app_name: project.root_app,
      root_app_module: inspect(project.root_mod),
      lib_web_name: project.lib_web_name,
      web_app_name: project.web_app,
      endpoint_module: inspect(Module.concat(project.web_namespace, Endpoint)),
      web_namespace: inspect(project.web_namespace),
      # CodeMySpec namespaces. Test support lives under <App>Test and BDD
      # spec files under <App>Spex, each its own top-level boundary, so the
      # boundary compiler can stop test code reaching past the web layer.
      test_namespace: inspect(Module.concat(["#{project.root_mod}Test"])),
      spex_namespace: inspect(Module.concat(["#{project.root_mod}Spex"])),
      phoenix_dep: phoenix_dep(phoenix_path),
      phoenix_dep_umbrella_root: phoenix_dep(phoenix_path_umbrella_root),
      phoenix_js_path: phoenix_js_path(phoenix_path),
      phoenix_version: @phoenix_version,
      pubsub_server: pubsub_server,
      secret_key_base_dev: random_string(64),
      secret_key_base_test: random_string(64),
      signing_salt: random_string(8),
      lv_signing_salt: random_string(8),
      in_umbrella: project.in_umbrella?,
      asset_builders: Enum.filter([tailwind && :tailwind, esbuild && :esbuild], & &1),
      javascript: esbuild,
      css: tailwind,
      mailer: mailer,
      ecto: ecto,
      html: html,
      live: live,
      live_comment: if(live, do: nil, else: "// "),
      dashboard: dashboard,
      gettext: gettext,
      adapter_app: adapter_app,
      adapter_module: adapter_module,
      adapter_config: adapter_config,
      web_adapter_app: web_adapter_app,
      web_adapter_module: web_adapter_module,
      web_adapter_vsn: web_adapter_vsn,
      web_adapter_docs: web_adapter_docs,
      generators: nil_if_empty(project.generators ++ adapter_generators(adapter_config)),
      namespaced?: namespaced?(project),
      dev: dev,
      from_elixir_install: from_elixir_install,
      elixir_install_otp_bin_path: from_elixir_install && elixir_install_otp_bin_path(),
      elixir_install_bin_path: from_elixir_install && elixir_install_bin_path(),
      inside_docker_env?: inside_docker_env?,
      agents_md: agents_md,
      config_regex_E: Version.match?(System.version(), "~> 1.19.3 or ~> 1.20") && "E" || ""
    ]

    %{project | binding: binding}
  end

  def elixir_install_otp_bin_path do
    "erl"
    |> System.find_executable()
    |> Path.split()
    |> Enum.drop(-1)
    |> Path.join()
    |> Path.relative_to(System.user_home())
  end

  def elixir_install_bin_path do
    "elixir"
    |> System.find_executable()
    |> Path.split()
    |> Enum.drop(-1)
    |> Path.join()
    |> Path.relative_to(System.user_home())
  end

  defp namespaced?(project) do
    Macro.camelize(project.app) != inspect(project.app_mod)
  end

  def gen_ecto_config(%Project{project_path: project_path, binding: binding}) do
    adapter_config = binding[:adapter_config]

    config_inject(project_path, "config/dev.exs", """
    import Config

    # Configure your database
    config :#{binding[:app_name]}, #{binding[:app_module]}.Repo#{kw_to_config(adapter_config[:dev])}
    """)

    config_inject(project_path, "config/test.exs", """
    import Config

    # Configure your database
    #{adapter_config[:test_preamble]}config :#{binding[:app_name]}, #{binding[:app_module]}.Repo#{kw_to_config(adapter_config[:test])}
    """)

    prod_only_config_inject(project_path, "config/runtime.exs", """
    #{adapter_config[:prod_variables]}

    config :#{binding[:app_name]}, #{binding[:app_module]}.Repo,
      #{adapter_config[:prod_config]}
    """)
  end

  defp get_pubsub_server(module) do
    module
    |> Module.split()
    |> hd()
    |> Module.concat(PubSub)
  end

  defp get_ecto_adapter("mssql", app, module) do
    {:tds, Ecto.Adapters.Tds, socket_db_config(app, module, "sa", "some!Password")}
  end

  defp get_ecto_adapter("mysql", app, module) do
    {:myxql, Ecto.Adapters.MyXQL, socket_db_config(app, module, "root", "")}
  end

  defp get_ecto_adapter("postgres", app, module) do
    {:postgrex, Ecto.Adapters.Postgres, socket_db_config(app, module, "postgres", "postgres")}
  end

  defp get_ecto_adapter("sqlite3", app, module) do
    {:ecto_sqlite3, Ecto.Adapters.SQLite3, fs_db_config(app, module)}
  end

  defp get_ecto_adapter(db, _app, _mod) do
    Mix.raise("Unknown database #{inspect(db)}")
  end

  defp get_web_adapter("cowboy"),
    do:
      {:plug_cowboy, "~> 2.7", Phoenix.Endpoint.Cowboy2Adapter,
       "https://plug-cowboy.hexdocs.pm/Plug.Cowboy.html"}

  defp get_web_adapter("bandit"),
    do:
      {:bandit, "~> 1.5", Bandit.PhoenixAdapter,
       "https://bandit.hexdocs.pm/Bandit.html#t:options/0"}

  defp get_web_adapter(other), do: Mix.raise("Unknown web adapter #{inspect(other)}")

  defp fs_db_config(app, module) do
    [
      dev: [
        database: {:literal, ~s|Path.expand("../#{app}_dev.db", __DIR__)|},
        pool_size: 5,
        stacktrace: true,
        show_sensitive_data_on_connection_error: true
      ],
      test: [
        database: {:literal, ~s|Path.expand("../#{app}_test.db", __DIR__)|},
        pool_size: 5,
        pool: Ecto.Adapters.SQL.Sandbox
      ],
      test_setup_all: "Ecto.Adapters.SQL.Sandbox.mode(#{inspect(module)}.Repo, :manual)",
      test_setup: """
          pid = Ecto.Adapters.SQL.Sandbox.start_owner!(#{inspect(module)}.Repo, shared: not tags[:async])
          on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)\
      """,
      prod_variables: """
      database_path =
        System.get_env("DATABASE_PATH") ||
          raise \"""
          environment variable DATABASE_PATH is missing.
          For example: /etc/#{app}/#{app}.db
          \"""
      """,
      prod_config: """
      database: database_path,
      pool_size: String.to_integer(System.get_env("POOL_SIZE") || "5")
      """
    ]
  end

  defp socket_db_config(app, module, user, pass) do
    [
      dev: [
        username: user,
        password: pass,
        hostname: "localhost",
        database: "#{app}_dev",
        stacktrace: true,
        show_sensitive_data_on_connection_error: true,
        pool_size: 10
      ],
      test_preamble: """
      #
      # MIX_TEST_PARTITION gives built-in test partitioning in CI — run
      # `mix help test` for more. Unset, it defaults to one database per
      # checkout, so two checkouts cannot re-schema each other.
      #
      # A linked git worktree shares this machine's database server. Running the
      # suite in one migrates the database every other checkout is using, from
      # whatever branch that one happens to be on. The symptoms never name the
      # cause: undefined modules first, then NOT NULL violations on columns the
      # code has never heard of, as the schema shifts under successive runs.
      #
      # In a linked worktree `.git` is a file pointing at the real git dir rather
      # than a directory. That is the whole test. The primary checkout keeps the
      # bare name.
      #
      # These databases are disposable and nothing sweeps them: `mix ecto.drop`
      # in a worktree you are finished with.
      #
      # The recorded name wins over everything except the analyzer's own
      # sub-partition. `mix cms.harness.onboard` writes it into
      # `.claude/settings.local.json`, and that file is the answer — read here
      # rather than taken from the environment, because the variable only
      # reaches a process Claude Code exported it into. Anything else that
      # runs the suite (an analyzer, a script, a shell you opened yourself) got
      # a different database from the same checkout, and the two disagreed
      # about the schema without either of them being wrong.
      #
      # Read as text rather than through a library: config runs before deps are
      # loaded, so there is nothing to call yet.
      recorded_partition =
        with {:ok, contents} <-
               File.read(Path.join(File.cwd!(), ".claude/settings.local.json")),
             [_, value] <-
               Regex.run(~r/"MIX_TEST_PARTITION"\\s*:\\s*"([^"]+)"/, contents) do
          value
        else
          _ -> nil
        end

      requested_partition = System.get_env("MIX_TEST_PARTITION")

      # The one environment value allowed to win over the recorded one. A
      # harness analyzer gives its exunit and spex sweeps their own database by
      # appending a letter to this copy's own recorded partition (an "a" for
      # exunit, an "s" for spex), and MIX_TEST_PARTITION is the only channel it
      # has to say so. Recorded-first, full stop, silently drops that suffix
      # and collapses both sweeps and an interactive mix test onto one
      # database — a sweep truncating under the suite still using it.
      #
      # Narrow on purpose: not "an environment value" but "the recorded value
      # plus one suffix" — a name that can only describe *this* working copy.
      # A value inherited from another worktree cannot match, and still loses.
      own_sub_partition? =
        is_binary(recorded_partition) and is_binary(requested_partition) and
          requested_partition in [recorded_partition <> "a", recorded_partition <> "s"]

      partition =
        cond do
          own_sub_partition? ->
            requested_partition

          recorded_partition ->
            recorded_partition

          requested_partition ->
            requested_partition

          File.regular?(Path.join(File.cwd!(), ".git")) ->
            "_" <> Path.basename(File.cwd!())

          true ->
            ""
        end

      """,
      test: [
        username: user,
        password: pass,
        hostname: "localhost",
        database: {:literal, ~s|"#{app}_test\#{partition}"|},
        pool: Ecto.Adapters.SQL.Sandbox,
        pool_size: {:literal, ~s|System.schedulers_online() * 2|}
      ],
      test_setup_all: "Ecto.Adapters.SQL.Sandbox.mode(#{inspect(module)}.Repo, :manual)",
      test_setup: """
          pid = Ecto.Adapters.SQL.Sandbox.start_owner!(#{inspect(module)}.Repo, shared: not tags[:async])
          on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)\
      """,
      prod_variables: """
      database_url =
        System.get_env("DATABASE_URL") ||
          raise \"""
          environment variable DATABASE_URL is missing.
          For example: ecto://USER:PASS@HOST/DATABASE
          \"""

      maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

      """,
      prod_config: """
      # ssl: true,
      url: database_url,
      pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
      # For machines with several cores, consider starting multiple pools of `pool_size`
      # pool_count: 4,
      socket_options: maybe_ipv6
      """
    ]
  end

  defp kw_to_config(kw) do
    Enum.map(kw, fn
      {k, {:literal, v}} -> ",\n  #{k}: #{v}"
      {k, v} -> ",\n  #{k}: #{inspect(v)}"
    end)
  end

  defp adapter_generators(adapter_config) do
    adapter_config
    |> Keyword.take([:binary_id, :migration, :sample_binary_id])
    |> Enum.filter(fn {_, value} -> not is_nil(value) end)
  end

  defp nil_if_empty([]), do: nil
  defp nil_if_empty(other), do: other

  defp phoenix_path(%Project{} = project, true = _dev, umbrella_root?) do
    absolute = Path.expand(project.project_path)
    relative = Path.relative_to(absolute, @phoenix)

    if absolute == relative do
      Mix.raise("--dev projects must be generated inside Phoenix directory")
    end

    project
    |> phoenix_path_prefix(umbrella_root?)
    |> Path.join(relative)
    |> Path.split()
    |> Enum.map(fn _ -> ".." end)
    |> Path.join()
  end

  defp phoenix_path(%Project{}, false = _dev, _umbrella_root?) do
    "deps/phoenix"
  end

  defp phoenix_path_prefix(%Project{in_umbrella?: false}, _), do: ".."
  defp phoenix_path_prefix(%Project{in_umbrella?: true}, true = _umbrella_root?), do: ".."
  defp phoenix_path_prefix(%Project{in_umbrella?: true}, false = _umbrella_root?), do: "../../../"

  case @phoenix_version do
    %Version{pre: "dev"} ->
      defp phoenix_dep("deps/phoenix") do
        ~s[{:phoenix, github: "phoenixframework/phoenix", override: true}]
      end

    %Version{pre: ["rc", _]} ->
      defp phoenix_dep("deps/phoenix") do
        ~s[{:phoenix, "~> #{unquote(to_string(@phoenix_version))}", override: true}]
      end

    %Version{} ->
      defp phoenix_dep("deps/phoenix") do
        ~s[{:phoenix, "~> #{unquote(to_string(@phoenix_version))}"}]
      end
  end

  defp phoenix_dep(path),
    do: ~s[{:phoenix, path: #{inspect(path)}, override: true}]

  defp phoenix_js_path("deps/phoenix"), do: "phoenix"
  defp phoenix_js_path(path), do: "../../#{path}/"

  defp random_string(length) do
    :crypto.strong_rand_bytes(length) |> Base.encode64(padding: false) |> binary_part(0, length)
  end

  # In the context of a HEEx attribute value, transforms a given message into a
  # dynamic `gettext` call or a fixed-value string attribute, depending on the
  # `gettext?` parameter.
  #
  # ## Examples
  #
  #     iex> ~s|<tag attr=#{maybe_heex_attr_gettext("Hello", true)} />|
  #     ~S|<tag attr={gettext("Hello")} />|
  #
  #     iex> ~s|<tag attr=#{maybe_heex_attr_gettext("Hello", false)} />|
  #     ~S|<tag attr="Hello" />|
  def maybe_heex_attr_gettext(message, gettext?) do
    if gettext? do
      ~s|{gettext(#{inspect(message)})}|
    else
      inspect(message)
    end
  end

  # In the context of an EEx template, transforms a given message into a dynamic
  # `gettext` call or the message as is, depending on the `gettext?` parameter.
  #
  # ## Examples
  #
  #     iex> ~s|<tag>#{maybe_eex_gettext("Hello", true)}</tag>|
  #     ~S|<tag>{gettext("Hello")}</tag>|
  #
  #     iex> ~s|<tag>#{maybe_eex_gettext("Hello", false)}</tag>|
  #     ~S|<tag>Hello</tag>|
  def maybe_eex_gettext(message, gettext?) do
    if gettext? do
      ~s|{gettext(#{inspect(message)})}|
    else
      message
    end
  end
end
