defmodule Phx.New.Single do
  @moduledoc false
  use Phx.New.Generator
  alias Phx.New.{Project}

  template(:new, [
    {:config, :project,
     "phx_single/config/config.exs.eex": "config/config.exs",
     "phx_single/config/dev.exs.eex": "config/dev.exs",
     "phx_single/config/prod.exs.eex": "config/prod.exs",
     "phx_single/config/runtime.exs.eex": "config/runtime.exs",
     "phx_single/config/test.exs.eex": "config/test.exs"},
    {:eex, :web,
     # CodeMySpec: the Application module supervises both the Repo and the
     # Endpoint, so it belongs to the web namespace, not the app one.
     "phx_single/lib/app_name/application.ex.eex": "lib/:lib_web_name/application.ex",
     "phx_single/lib/app_name.ex.eex": "lib/:app.ex",
     "phx_web/controllers/error_json.ex.eex": "lib/:lib_web_name/controllers/error_json.ex",
     "phx_web/controllers/verify_controller.ex.eex":
       "lib/:lib_web_name/controllers/verify_controller.ex",
     # Mints the token the preview pane's own frame redeems to sign in without
     # ever asking Google or GitHub to render inside an iframe — see the
     # controller's own moduledoc for why the deploy key alone cannot do this.
     "phx_web/controllers/preview_login_controller.ex.eex":
       "lib/:lib_web_name/controllers/preview_login_controller.ex",
     # Ships regardless of whether inbound mail setup has run yet, so a
     # domain pointed here early gets a real (if unverified) answer instead
     # of a 404.
     "phx_web/controllers/resend_webhook_controller.ex.eex":
       "lib/:lib_web_name/controllers/resend_webhook_controller.ex",
     "phx_web/cache_body_reader.ex.eex": "lib/:lib_web_name/cache_body_reader.ex",
     "phx_web/endpoint.ex.eex": "lib/:lib_web_name/endpoint.ex",
     "phx_web/router.ex.eex": "lib/:lib_web_name/router.ex",
     "phx_web/telemetry.ex.eex": "lib/:lib_web_name/telemetry.ex",
     "phx_single/lib/app_name_web.ex.eex": "lib/:lib_web_name.ex",
     "phx_single/mix.exs.eex": "mix.exs",
     "phx_single/README.md.eex": "README.md",
     "phx_single/formatter.exs.eex": ".formatter.exs",
     "phx_single/gitignore.eex": ".gitignore",
     # mix.exs declares `elixir: "~> 1.20"`, and without a pin beside it the
     # app simply refuses to run anywhere the default is older:
     #
     #   ** (Mix) You're trying to run :my_app on Elixir v1.19.4 but it has
     #   declared in its mix.exs file it supports only Elixir ~> 1.20
     #
     # Which is a true statement that names neither the fix nor the version to
     # install, and it arrives on the first `mix` command in a brand new app.
     # Worse, `mix deps.get` succeeds first — so the tree looks fine right up
     # until the first task that matters.
     "phx_single/tool_versions.eex": ".tool-versions",
     "phx_test/support/conn_case.ex.eex": "test/support/conn_case.ex",
     "phx_single/test/test_helper.exs.eex": "test/test_helper.exs",
     "phx_test/controllers/error_json_test.exs.eex":
       "test/:lib_web_name/controllers/error_json_test.exs"},
    {:keep, :web,
     "phx_web/controllers": "lib/:lib_web_name/controllers",
     "phx_test/controllers": "test/:lib_web_name/controllers"}
  ])

  template(:gettext, [
    {:eex, :web,
     "phx_gettext/gettext.ex.eex": "lib/:lib_web_name/gettext.ex",
     "phx_gettext/en/LC_MESSAGES/errors.po.eex": "priv/gettext/en/LC_MESSAGES/errors.po",
     "phx_gettext/errors.pot.eex": "priv/gettext/errors.pot"}
  ])

  template(:html, [
    {:eex, :web,
     "phx_web/controllers/error_html.ex.eex": "lib/:lib_web_name/controllers/error_html.ex",
     "phx_test/controllers/error_html_test.exs.eex":
       "test/:lib_web_name/controllers/error_html_test.exs",
     "phx_web/components/core_components.ex.eex":
       "lib/:lib_web_name/components/core_components.ex",
     "phx_web/controllers/page_controller.ex.eex":
       "lib/:lib_web_name/controllers/page_controller.ex",
     "phx_web/controllers/page_html.ex.eex": "lib/:lib_web_name/controllers/page_html.ex",
     "phx_web/controllers/page_html/home.html.heex.eex":
       "lib/:lib_web_name/controllers/page_html/home.html.heex",
     "phx_test/controllers/page_controller_test.exs.eex":
       "test/:lib_web_name/controllers/page_controller_test.exs",
     "phx_web/components/layouts/root.html.heex.eex":
       "lib/:lib_web_name/components/layouts/root.html.heex",
     "phx_web/components/layouts.ex.eex": "lib/:lib_web_name/components/layouts.ex"},
    {:eex, :web, "phx_assets/logo.svg.eex": "priv/static/images/logo.svg"}
  ])

  template(:ecto, [
    {:eex, :app,
     "phx_ecto/repo.ex.eex": "lib/:app/repo.ex",
     "phx_ecto/formatter.exs.eex": "priv/repo/migrations/.formatter.exs",
     "phx_ecto/seeds.exs.eex": "priv/repo/seeds.exs",
     "phx_ecto/data_case.ex.eex": "test/support/data_case.ex"},
    {:keep, :app, "phx_ecto/priv/repo/migrations": "priv/repo/migrations"}
  ])

  template(:css, [
    {:eex, :web,
     "phx_assets/app.css.eex": "assets/css/app.css",
     "phx_assets/heroicons.js.eex": "assets/vendor/heroicons.js",
     "phx_assets/daisyui.js.eex": "assets/vendor/daisyui.js",
     "phx_assets/daisyui-theme.js.eex": "assets/vendor/daisyui-theme.js"}
  ])

  template(:js, [
    {:eex, :web,
     "phx_assets/app.js.eex": "assets/js/app.js",
     "phx_assets/topbar.js.eex": "assets/vendor/topbar.js",
     "phx_assets/tsconfig.json.eex": "assets/tsconfig.json"}
  ])

  template(:no_js, [
    {:text, :web, "phx_static/app.js": "priv/static/assets/js/app.js"}
  ])

  template(:no_css, [
    {
      :text,
      :web,
      # the default.css file can be re-created by using the recreate_default_css.exs file
      # in the installer folder: `elixir installer/recreate_default_css.exs`
      "phx_static/app.css": "priv/static/assets/css/app.css",
      "phx_static/default.css": "priv/static/assets/default.css"
    }
  ])

  template(:static, [
    {:text, :web,
     "phx_static/robots.txt": "priv/static/robots.txt",
     "phx_static/favicon.ico": "priv/static/favicon.ico"}
  ])

  template(:mailer, [
    {:eex, :app, "phx_mailer/lib/app_name/mailer.ex.eex": "lib/:app/mailer.ex"}
  ])

  # CodeMySpec harness files whose target path is a fixed string. The
  # app-name-prefixed ones (test/support/<app>_spex.ex and friends) cannot
  # live here: Project.join_path/3 expands `:key` against the Project struct,
  # and `:app_spex` would be read as one key and blow up. Those are rendered
  # by gen_cms/1 below.
  template(:cms, [
    {:eex, :project, "cms/credo.exs.eex": ".credo.exs"},
    # The harness calls `just init-worktree` to make a working copy, and a
    # promotion calls `just restart` to bring the app up on merged code —
    # refusing outright when there is no justfile. A generated project needs
    # both from the start or it cannot take part in either.
    {:eex, :project, "cms/justfile.eex": "justfile"},
    {:eex, :project, "cms/conn_case_compat.ex.eex": "test/support/conn_case_compat.ex"},
    {:eex, :project, "cms/data_case_compat.ex.eex": "test/support/data_case_compat.ex"}
  ])

  # Declared only so __before_compile__ emits render/3 clauses for these
  # sources. gen_cms/1 renders them and writes to app-name-prefixed paths;
  # the targets below are never used and are placeholders.
  template(:cms_extra, [
    {:eex, :project,
     "cms/spex_boundary.ex.eex": "test/support/spex_boundary.ex",
     "cms/test_boundary.ex.eex": "test/support/test_boundary.ex",
     "cms/spex_case.ex.eex": "test/support/spex_case.ex"}
  ])

  # What every journey walk is written on (ClientUtils.JourneyCase); needs HTML.
  template(:cms_journey, [
    {:eex, :project,
     "cms/journey_case.ex.eex": "test/support/journeys/journey_case.ex",
     "cms/journey_steps.ex.eex": "test/support/journeys/journey_steps.ex",
     "cms/journey_world.ex.eex": "test/support/journeys/journey_world.ex"}
  ])

  # CodeMySpec hosting's files: copies of client_utils'
  # priv/templates/hosting, rendered with its installer's assigns, so a
  # generated app is what `mix client_utils.hosting.install` leaves. The suite
  # compares the two. Always emitted, no flag. gen_deploy/1 renders them; the
  # targets with `:env` and `:lib_web_name` are filled in there.
  template(:hosting, [
    {:eex, :project,
     "hosting/docker/Dockerfile.eex": "Dockerfile",
     "hosting/kamal/deploy.yml.eex": "config/deploy.yml",
     "hosting/kamal/deploy.env.yml.eex": "config/deploy.:env.yml",
     "hosting/kamal/secrets.eex": ".kamal/secrets",
     "hosting/kamal/secrets-common.eex": ".kamal/secrets-common",
     "hosting/bin/server.eex": "rel/overlays/bin/server",
     "hosting/bin/migrate.eex": "rel/overlays/bin/migrate",
     "hosting/callers/provision-environment.yml.eex":
       ".github/workflows/provision-environment.yml",
     "hosting/callers/deploy.yml.eex": ".github/workflows/deploy.yml",
     "hosting/callers/backup.yml.eex": ".github/workflows/backup.yml",
     "hosting/callers/restore.yml.eex": ".github/workflows/restore.yml",
     "hosting/release.ex.eex": "lib/:app/release.ex",
     "hosting/health_controller.ex.eex": "lib/:lib_web_name/controllers/health_controller.ex"}
  ])

  # Equal to ClientUtils.Hosting's pin/0 and collector/0: the suite fails when
  # they differ.
  @hosting_pin "workflows-v1"
  @hosting_collector "http://cms-otel-collector:4318"
  @hosting_environments ~w(dev uat prod)

  def prepare_project(%Project{app: app, base_path: base_path} = project) when not is_nil(app) do
    if in_umbrella?(base_path) do
      %{project | in_umbrella?: true, project_path: Path.dirname(Path.dirname(base_path))}
    else
      %{project | in_umbrella?: false, project_path: base_path}
    end
    |> put_app()
    |> put_root_app()
    |> put_web_app()
  end

  defp put_app(%Project{base_path: base_path} = project) do
    %{project | app_path: base_path}
  end

  defp put_root_app(%Project{app: app, opts: opts} = project) do
    %{
      project
      | root_app: app,
        root_mod: Module.concat([opts[:module] || Macro.camelize(app)])
    }
  end

  defp put_web_app(%Project{app: app} = project) do
    %{
      project
      | web_app: app,
        lib_web_name: "#{app}_web",
        web_namespace: Module.concat(["#{project.root_mod}Web"]),
        web_path: project.base_path
    }
  end

  def generate(%Project{} = project) do
    copy_from(project, __MODULE__, :new)
    # The aliases' width depends on the app's name: left as templated, a fresh project failed its own format check.
    mix_exs = Path.join(project.project_path, "mix.exs")
    File.write!(mix_exs, [Code.format_string!(File.read!(mix_exs)), "\n"])

    # `just demo` walks the journeys in a browser Playwright drives, from the project's own assets folder.
    if project.binding[:html] do
      assets = Path.join(project.project_path, "assets")
      File.mkdir_p!(assets)

      File.write!(
        Path.join(assets, "package.json"),
        ~s|{\n  "private": true,\n  "devDependencies": {\n    "playwright": "^1.50.0"\n  }\n}\n|
      )
    end

    generate_agents_md(project)

    if Project.ecto?(project), do: gen_ecto(project)
    if Project.html?(project), do: gen_html(project)
    if Project.mailer?(project), do: gen_mailer(project)
    if Project.gettext?(project), do: gen_gettext(project)

    gen_assets(project)
    gen_cms(project)
    gen_deploy(project)
    project
  end

  @doc """
  Emits the CodeMySpec harness files.

  Between this and the template edits, a generated project satisfies every
  `CodeMySpec.AgentTasks.ProjectSetup` check on first sync — no agent pass.

  `.code_my_spec/AGENTS.md`, `CLAUDE.md`, and `.code_my_spec/rules/` are
  deliberately absent: the harness owns that content and installs it at
  `cms init`, so it has exactly one source of truth.
  """
  def gen_cms(%Project{} = project) do
    copy_from(project, __MODULE__, :cms)
    credo = Path.join(project.project_path, ".credo.exs")
    if File.exists?(credo), do: File.write!(credo, [Code.format_string!(File.read!(credo)), "\n"])
    if project.binding[:html], do: copy_from(project, __MODULE__, :cms_journey)

    app = project.binding[:app_name]

    for {template, target} <- [
          {"cms/spex_boundary.ex.eex", "test/support/#{app}_spex.ex"},
          {"cms/test_boundary.ex.eex", "test/support/#{app}_test_boundary.ex"},
          {"cms/spex_case.ex.eex", "test/support/#{app}_spex_case.ex"}
        ] do
      contents = render(:cms_extra, template, project.binding)
      target = Path.join(project.project_path, target)
      Mix.Generator.create_file(target, Phx.New.Format.format(contents, target))
    end

    # Spec directories the harness writes into. `.gitkeep` files rather than
    # bare mkdir: git does not track empty directories, and the structure has
    # to survive a clone for the setup check to keep passing.
    for dir <- [
          ".code_my_spec/rules",
          ".code_my_spec/spec/#{app}",
          ".code_my_spec/spec/#{app}_web"
        ] do
      Mix.Generator.create_file(Path.join([project.project_path, dir, ".gitkeep"]), "")
    end

    project
  end

  @doc """
  Emits CodeMySpec hosting's files: the image, Kamal's base config and one
  destination per environment, the workflow callers, the release scripts and
  module, and the health controller.
  """
  def gen_deploy(%Project{} = project) do

    app_module = project.binding[:app_module]

    assigns = [
      app: project.app,
      web: project.binding[:web_namespace],
      repo: "#{app_module}.Repo",
      release: "#{app_module}.Release",
      collector: @hosting_collector,
      pin: @hosting_pin,
      elixir: Phx.New.Toolchain.elixir(),
      otp: Phx.New.Toolchain.otp(),
      image_date: Phx.New.Toolchain.image_date(),
      # A generated app's assets/package.json names only Playwright, for its
      # journey tests: the bundle imports nothing from npm, so the image needs none.
      npm: false
    ]

    for {:eex, :project, files} <- template_files(:hosting),
        {source, target} <- files,
        env <- if(target =~ ":env", do: @hosting_environments, else: [nil]) do
      target =
        target
        |> String.replace(":env", to_string(env))
        |> String.replace(":lib_web_name", project.lib_web_name)
        |> String.replace(":app", project.app)

      target = Path.join(project.project_path, target)
      contents = render(:hosting, to_string(source), [env: env] ++ assigns)
      Mix.Generator.create_file(target, Phx.New.Format.format(contents, target))
    end

    # The Dockerfile copies envs/, where provisioning writes each
    # environment's encrypted file.
    Mix.Generator.create_file(Path.join(project.project_path, "envs/.gitkeep"), "")

    # `server` is the container's CMD: a non-executable one fails at container
    # start with a permission error.
    for script <- ["rel/overlays/bin/migrate", "rel/overlays/bin/server"] do
      File.chmod!(Path.join(project.project_path, script), 0o755)
    end

    project
  end

  def gen_html(project) do
    copy_from(project, __MODULE__, :html)
  end

  def gen_gettext(project) do
    copy_from(project, __MODULE__, :gettext)
  end

  def gen_ecto(project) do
    copy_from(project, __MODULE__, :ecto)
    gen_ecto_config(project)
  end

  def gen_assets(%Project{} = project) do
    javascript? = Project.javascript?(project)
    css? = Project.css?(project)
    html? = Project.html?(project)

    copy_from(project, __MODULE__, :static)

    if html? or javascript? do
      command = if javascript?, do: :js, else: :no_js
      copy_from(project, __MODULE__, command)
    end

    if html? or css? do
      command = if css?, do: :css, else: :no_css
      copy_from(project, __MODULE__, command)
    end
  end

  def gen_mailer(%Project{} = project) do
    copy_from(project, __MODULE__, :mailer)
  end
end
