Code.require_file("mix_helper.exs", __DIR__)

defmodule Mix.Tasks.Cms.NewTest do
  @moduledoc """
  Asserts that a generated project satisfies every
  `CodeMySpec.AgentTasks.ProjectSetup` step without an agent touching it.

  The assertions below are deliberately written as the *same predicates*
  CodeMySpec applies at sync time in `Files.FileSync` — the regexes and
  string checks are copied from `validate_mix_exs/1`, `validate_credo_exs/1`,
  and friends. That is the point of this file: if either side changes, this
  test fails, instead of the drift only showing up as a project that quietly
  needs a manual setup pass.

  Four steps are NOT covered here (AgentsMd, ClaudeMd, Rules, CredoChecks).
  Those are installed by the harness at `cms init` from content it owns, so
  they are tested on the CodeMySpec side in
  `test/code_my_spec/mcp_servers/bootstrap/installers_test.exs`.
  """
  use ExUnit.Case, async: false
  import MixHelper

  @app_name "cms_blog"

  setup do
    send(self(), {:mix_shell_input, :yes?, false})
    :ok
  end

  # Templates explain their design choices in comments, which means a comment
  # can legitimately name the very thing the code must not do. Assertions
  # about behaviour should look at code.
  defp strip_comments(source) do
    source
    |> String.split("\n")
    |> Enum.reject(&String.starts_with?(String.trim(&1), "#"))
    |> Enum.join("\n")
  end

  # The generated CI starts with `mix format --check-formatted`. There are no
  # deps here to format with, so this checks what a name changes: no line of
  # code is longer than the formatter allows, and none lost its style.
  test "an app with a long name is formatted" do
    in_tmp("an app with a long name is formatted", fn ->
      name = "another_rather_long_project_name_that_someone_could_well_type"
      Mix.Tasks.Cms.New.run([name, "--binary-id", "--no-install"])

      for file <- Path.wildcard("#{name}/**/*.{ex,exs}"),
          contents = File.read!(file) do
        assert contents == contents |> Phx.New.Format.format(file) |> IO.iodata_to_binary(), file
      end

      router = File.read!("#{name}/lib/#{name}_web/router.ex")
      assert router =~ "plug :accepts, [\"html\"]"

      controller = File.read!("#{name}/lib/#{name}_web/controllers/preview_login_controller.ex")

      refute controller =~ "configured_key, do: Application"
    end)
  end

  test "a working copy started by just serve uses the database it was given" do
    in_tmp("dev database", fn ->
      Mix.Tasks.Cms.New.run([@app_name])

      assert File.read!("#{@app_name}/config/dev.exs") =~
               ~s|database: System.get_env("DATABASE_NAME", "#{@app_name}_dev")|
    end)
  end

  test "generated project satisfies the ProjectSetup steps" do
    in_tmp("cms new", fn ->
      Mix.Tasks.Cms.New.run([@app_name])

      # --- ApplicationInWeb ------------------------------------------------
      refute File.exists?("cms_blog/lib/cms_blog/application.ex"),
             "Application must not remain in the core namespace"

      assert_file("cms_blog/lib/cms_blog_web/application.ex", fn file ->
        assert file =~ "defmodule CmsBlogWeb.Application do"
        assert file =~ "name: CmsBlogWeb.Supervisor"
      end)

      assert_file("cms_blog/mix.exs", fn file ->
        # validate_codemyspec_deps/1
        for dep <- ~w(credo client_utils sobelow sexy_spex boundary code_my_spec_generators) do
          assert Regex.match?(~r/\{:#{dep}[,\s]/, file), "missing dep :#{dep} in mix.exs"
        end

        # validate_compilers/1
        assert Regex.match?(~r/compilers.*:boundary/s, file)
        assert Regex.match?(~r/compilers.*:spex/s, file)

        # validate_spex_config/1
        assert Regex.match?(~r/spex:\s*:test/, file)

        # extract_app_name_result/1
        assert Regex.match?(~r/app:\s*:(\w+)/, file)

        # mod: must follow the Application module into the web namespace
        assert file =~ "mod: {CmsBlogWeb.Application, []}"

        # :diagnostics comes from :client_utils and :boundary from :boundary;
        # neither may be dev-only or the compiler is absent in test/prod
        refute Regex.match?(~r/\{:boundary,[^}]*only:/, file)
        refute Regex.match?(~r/\{:client_utils,[^}]*only:/, file)
      end)

      # --- TestSupportNamespace --------------------------------------------
      assert_file("cms_blog/test/support/conn_case.ex", fn file ->
        assert file =~ "defmodule CmsBlogTest.ConnCase do"
      end)

      assert_file("cms_blog/test/support/data_case.ex", fn file ->
        assert file =~ "defmodule CmsBlogTest.DataCase do"
      end)

      # Shims so stock `mix phx.gen.*` output still compiles
      assert_file("cms_blog/test/support/conn_case_compat.ex", fn file ->
        assert file =~ "defmodule CmsBlogWeb.ConnCase do"
        assert file =~ "use CmsBlogTest.ConnCase, unquote(opts)"
      end)

      assert_file("cms_blog/test/support/data_case_compat.ex", fn file ->
        assert file =~ "defmodule CmsBlog.DataCase do"
        assert file =~ "use CmsBlogTest.DataCase, unquote(opts)"
      end)

      # --- TestBoundaries ---------------------------------------------------
      assert_file("cms_blog/test/support/cms_blog_spex.ex", fn file ->
        assert file =~ "defmodule CmsBlogSpex do"
        # Must NOT depend on the test-support boundary; spex own their
        # sandbox. Assert on the deps list itself, not the whole file.
        assert file =~ "deps: [CmsBlog, CmsBlogWeb]"
      end)

      assert_file("cms_blog/test/support/cms_blog_test_boundary.ex", fn file ->
        assert file =~ "defmodule CmsBlogTest do"
        assert file =~ "use Boundary"
      end)

      # Root modules must be claimed, or every module warns "not included in
      # any boundary"
      assert_file("cms_blog/lib/cms_blog.ex", fn file ->
        assert file =~ "use Boundary"
      end)

      assert_file("cms_blog/lib/cms_blog_web.ex", fn file ->
        assert file =~ "use Boundary"
        assert file =~ "deps: [CmsBlog]"
      end)

      # --- SpexCase ---------------------------------------------------------
      assert_file("cms_blog/test/support/cms_blog_spex_case.ex", fn file ->
        assert file =~ "defmodule CmsBlogSpex.Case do"
        assert file =~ "use SexySpex"
        # Owns its sandbox rather than reaching into CmsBlogTest.DataCase.
        # Assert against CODE only: the template carries a comment explaining
        # why it doesn't delegate, and that comment necessarily names the
        # call it is declining to make.
        assert file =~ "Sandbox.start_owner!(CmsBlog.Repo"
        refute strip_comments(file) =~ "CmsBlogTest.DataCase"
      end)

      # --- CredoChecks ------------------------------------------------------
      # The framework checks come from client_utils; only local ones are required.
      assert_file("cms_blog/.credo.exs", fn file ->
        assert file =~ "ClientUtils.Check.NoControlFlowInTests"
        assert file =~ "credo_checks/local/checks.exs"
        refute file =~ "credo_checks/framework"
      end)

      # --- ProjectStructure -------------------------------------------------
      for dir <- ~w(rules spec/cms_blog spec/cms_blog_web) do
        assert File.dir?("cms_blog/.code_my_spec/#{dir}"),
               "missing .code_my_spec/#{dir}"

        assert File.exists?("cms_blog/.code_my_spec/#{dir}/.gitkeep"),
               ".code_my_spec/#{dir} needs a .gitkeep — git does not track empty dirs, " <>
                 "so the structure would not survive a clone"
      end
    end)
  end

  test "harness content the generator must NOT emit" do
    in_tmp("cms new no harness content", fn ->
      Mix.Tasks.Cms.New.run([@app_name])

      # These are installed by `cms init` from content the harness owns.
      # Emitting them here would create a second source of truth that
      # silently goes stale.
      refute File.exists?("cms_blog/.code_my_spec/AGENTS.md")
      refute File.exists?("cms_blog/CLAUDE.md")
      assert File.ls!("cms_blog/.code_my_spec/rules") == [".gitkeep"]
    end)
  end

  # One source of truth for the hosting shape: client_utils' installer. The
  # generator's templates are copies of its templates (an archive cannot call
  # it while generating), so a generated app must equal what
  # `mix client_utils.hosting.install --environments dev,uat,prod` writes.
  @hosting_templates Path.expand("../templates/hosting", __DIR__)

  test "the hosting templates are client_utils' own, file for file" do
    theirs = Application.app_dir(:client_utils, "priv/templates/hosting")

    files = fn root ->
      root |> Path.join("**") |> Path.wildcard() |> Enum.filter(&File.regular?/1)
    end

    relative = fn root ->
      root |> files.() |> Enum.map(&Path.relative_to(&1, root)) |> Enum.sort()
    end

    assert relative.(@hosting_templates) == relative.(theirs)

    for file <- relative.(theirs) do
      assert File.read!(Path.join(@hosting_templates, file)) ==
               File.read!(Path.join(theirs, file)),
             "templates/hosting/#{file} differs from client_utils': copy priv/templates/hosting over it"
    end
  end

  test "a generated project carries hosting's files as client_utils' installer writes them" do
    alias ClientUtils.Hosting
    alias Phx.New.Toolchain

    # The Dockerfile builds on the pair .tool-versions names. Bump both.
    assert Hosting.toolchain() ==
             [
               elixir: Toolchain.elixir(),
               otp: Toolchain.otp(),
               image_date: Toolchain.image_date()
             ],
           "Phx.New.Toolchain and ClientUtils.Hosting.toolchain/0 name different toolchains"

    in_tmp("cms new hosting", fn ->
      Mix.Tasks.Cms.New.run(["cms_blog", "--no-install"])

      # The installer's own assigns for this app.
      assigns = [
        app: :cms_blog,
        web: "CmsBlogWeb",
        repo: "CmsBlog.Repo",
        release: "CmsBlog.Release",
        collector: Hosting.collector()
      ]

      callers =
        for name <- Hosting.callers(),
            do: {".github/workflows/#{name}.yml", Hosting.caller(name, Hosting.pin())}

      destinations =
        for env <- ~w(dev uat prod) do
          {"config/deploy.#{env}.yml",
           Hosting.render("kamal/deploy.env.yml", [env: env] ++ assigns)}
        end

      expected =
        callers ++
          destinations ++
          [
            {"Dockerfile",
             Hosting.render("docker/Dockerfile", Hosting.toolchain() ++ [npm: false] ++ assigns)},
            {"config/deploy.yml", Hosting.render("kamal/deploy.yml", assigns)},
            {".kamal/secrets", Hosting.render("kamal/secrets", assigns)},
            {".kamal/secrets-common", Hosting.render("kamal/secrets-common", assigns)},
            {"rel/overlays/bin/server", Hosting.render("bin/server", assigns)},
            {"rel/overlays/bin/migrate", Hosting.render("bin/migrate", assigns)},
            {"lib/cms_blog/release.ex", Hosting.render("release.ex", assigns)},
            {"lib/cms_blog_web/controllers/health_controller.ex",
             Hosting.render("health_controller.ex", assigns)}
          ]

      for {path, content} <- expected do
        assert File.read!("cms_blog/#{path}") == content,
               "#{path} is not what client_utils' installer writes"
      end

      # Provisioning is hosting's workflow now: no scripts of the app's own.
      refute File.exists?("cms_blog/provision")

      # Journey tests: the deps, a port of its own per run, the one case they use, and the demo recipe.
      assert File.read!("cms_blog/mix.exs") =~ "{:phoenix_test_playwright,"
      assert File.read!("cms_blog/config/test.exs") =~ "PHX_TEST_PORT"
      assert File.read!("cms_blog/config/test.exs") =~ "endpoint: CmsBlogWeb.Endpoint"
      assert File.read!("cms_blog/test/test_helper.exs") =~ "CmsBlogWeb.Endpoint.url()"
      journey_case = File.read!("cms_blog/test/support/journeys/journey_case.ex")
      assert journey_case =~ "use ClientUtils.JourneyCase"
      assert journey_case =~ "&CmsBlogTest.DataCase.setup_sandbox/1"
      assert File.exists?("cms_blog/test/support/journeys/journey_steps.ex")
      assert File.exists?("cms_blog/test/support/journeys/journey_world.ex")
      assert File.read!("cms_blog/config/test.exs") =~ ~s|partition <> "_e2e"|
      assert File.read!("cms_blog/justfile") =~ "demo dir:"

      # What drills taught: a form is disabled until it will keep what is typed, a notice does not cover the menu, and a select's label sits beside it where a test finds it.
      agents = File.read!("cms_blog/AGENTS.md")
      assert agents =~ "use JourneyCase"
      refute agents =~ "Playwright.Case"
      assert agents =~ "fieldset disabled"
      assert agents =~ "## Words on the page"
      components = File.read!("cms_blog/lib/cms_blog_web/components/core_components.ex")
      refute components =~ "toast-top"
      assert components =~ ~s(<label :if={@label} for={@id} class="label mb-1">)

      for script <- Hosting.scripts() do
        assert Bitwise.band(File.stat!("cms_blog/#{script}").mode, 0o111) == 0o111,
               "#{script} is not executable, which fails at container start"
      end

      # What the installer edits in place, already as it leaves it: the route,
      # the health path past force_ssl (compile time and runtime must agree),
      # and the exporter config.
      assert_file(
        "cms_blog/lib/cms_blog_web/router.ex",
        ~s|get "/health", HealthController, :index|
      )

      assert_file("cms_blog/config/prod.exs", ~s|exclude: [paths: ["/health"]|)

      assert_file("cms_blog/config/runtime.exs", fn file ->
        assert file =~ ~s|exclude: [paths: ["/health"]|

        assert file =~ """
                 config :opentelemetry, traces_exporter: :otlp

                 config :opentelemetry_exporter,
                   otlp_protocol: :http_protobuf,
                   otlp_endpoint: System.get_env("OTEL_EXPORTER_OTLP_ENDPOINT", #{inspect(Hosting.collector())})
               """
      end)

      # The deploy workflow reads the version /health answers, so nothing may
      # answer the path before the controller does.
      assert_file("cms_blog/lib/cms_blog_web/endpoint.ex", fn file ->
        refute file =~ "/health"
      end)

      # The base config names no network: Kamal's merge cannot take one away,
      # and the dev box needs none.
      refute File.read!("cms_blog/config/deploy.yml") =~ ~r/^\s*(options|network):/m

      # The self-run deploy path this replaces. No env placeholder either:
      # provisioning takes an existing envs/<env>.enc.env for a provisioned
      # environment and decrypts it.
      for path <- ~w(bin .sops.yaml envs/prod.enc.env envs/uat.enc.env) do
        refute File.exists?("cms_blog/#{path}"), "the generator still emits #{path}"
      end

      # The Dockerfile copies envs/, so it has to be there.
      assert File.ls!("cms_blog/envs") == [".gitkeep"]

      # mix.exs declares `elixir: "~> 1.20"`, so without a pin beside it the app
      # refuses to run anywhere the default is older. The pin is the
      # generator's target toolchain, not whatever the generating machine runs.
      assert File.read!("cms_blog/.tool-versions") ==
               "erlang #{Toolchain.otp()}\nelixir #{Toolchain.elixir()}-otp-#{Toolchain.otp_major()}\n"
    end)
  end

  # A project's first CI runs `mix format --check-formatted` (`just ci`), so a
  # template the formatter would change fails every new project before any of
  # its own code exists. `--no-install` is how the preview server generates.
  #
  # Each file goes through the formatter the project's `.formatter.exs` names
  # for it, with that file's options, taken from this project's test
  # dependencies: nothing is fetched. `mix format` itself is not run, because
  # it reads the dependencies and the build of the project in the current
  # directory, and that is the generated one, which has neither.
  @deps_path Mix.Project.deps_path()

  for flags <- [[], ~w(--no-ecto), ~w(--no-live), ~w(--no-tailwind), ~w(--no-assets)] do
    test "a generated project is formatted (#{Enum.join(flags, " ")})" do
      in_tmp("cms new format", fn ->
        Mix.Tasks.Cms.New.run([@app_name, "--no-install" | unquote(flags)])

        assert File.cd!(@app_name, &unformatted/0) == []
      end)
    end
  end

  defp unformatted do
    {config, _} = Code.eval_file(".formatter.exs")
    assert config[:plugins] == [Phoenix.LiveView.HTMLFormatter]

    locals =
      Enum.flat_map(config[:import_deps], fn dep ->
        {exported, _} = Code.eval_file(Path.join([@deps_path, to_string(dep), ".formatter.exs"]))
        exported[:export][:locals_without_parens]
      end)

    files = config[:inputs] |> Enum.flat_map(&Path.wildcard(&1, match_dot: true)) |> Enum.uniq()
    assert Enum.any?(files, &String.ends_with?(&1, ".heex"))

    Enum.reject(files, fn file ->
      source = File.read!(file)

      formatted =
        if Path.extname(file) == ".heex" do
          Phoenix.LiveView.HTMLFormatter.format(source, extension: ".heex", file: file)
        else
          [Code.format_string!(source, file: file, locals_without_parens: locals), ?\n]
        end

      IO.iodata_to_binary(formatted) == source
    end)
  end

  @tag :boot
  @tag timeout: 600_000
  test "a generated project boots and serves before Sam owns any infrastructure" do
    in_tmp("cms new boot", fn ->
      Mix.Tasks.Cms.New.run(["cms_blog", "--no-install"])

      # Story 970 criterion 7980. The claim is that Sam can work locally
      # before he has a Hetzner account, a domain or a registry — so this
      # generates a project, builds it and asks it for a response, with no
      # provider credentials configured and no database created.
      File.cd!("cms_blog", fn ->
        {_, 0} = System.cmd("mix", ["deps.get"], stderr_to_stdout: true)
        {out, status} = System.cmd("mix", ["compile"], stderr_to_stdout: true)
        assert status == 0, "generated project did not compile:\n#{out}"

        port = "4399"

        # Killing the spawning Elixir process would not kill the OS process it
        # started — that leaves a server holding the port after the suite
        # exits, which is its own kind of mess. Kill by port instead.
        spawn(fn ->
          System.cmd("mix", ["phx.server"],
            env: [{"PORT", port}, {"MIX_ENV", "dev"}],
            stderr_to_stdout: true
          )
        end)

        on_exit(fn ->
          System.cmd("sh", ["-c", "lsof -ti tcp:#{port} | xargs kill -9 2>/dev/null || true"])
        end)

        # No database is created here, so /health answers 503: from the
        # controller in a release, from Phoenix.Ecto.CheckRepoStatus in dev.
        # Answering at all is the claim.
        assert await_health(port, 60) in ~w(200 503)
      end)
    end)
  end

  defp await_health(_port, 0), do: :never_answered

  defp await_health(port, attempts) do
    case System.cmd(
           "curl",
           ["-s", "-o", "/dev/null", "-w", "%{http_code}", "http://127.0.0.1:#{port}/health"],
           stderr_to_stdout: true
         ) do
      {status, 0} -> status
      _ -> Process.sleep(1_000) && await_health(port, attempts - 1)
    end
  end
end
