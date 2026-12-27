"""Webpack devserver rule definition."""

load("@aspect_rules_js//js:defs.bzl", "js_run_devserver")
load(":macro_args.bzl", "require_plain")
load(":webpack_binary.bzl", "webpack_binary")
load(":webpack_create_configs.bzl", "webpack_create_configs")

def webpack_devserver(
        name,
        node_modules,
        chdir = None,
        env = {},
        entry_point = None,
        entry_points = {},
        webpack_config = None,
        configure_mode = True,
        configure_devtool = True,
        args = [],
        data = [],
        mode = "development",
        **kwargs):
    """Runs the webpack devserver.

    This is a macro that uses
    [js_run_devserver](https://github.com/aspect-build/rules_js/blob/main/docs/js_run_devserver.md)
    under the hood.

    These arguments cannot be a `select()`: `chdir`, `configure_devtool`, `configure_mode`,
    `entry_point`, `entry_points`, `env`, `mode`, `node_modules` and `webpack_config`. The macro reads
    them to derive the targets and arguments, so it fails naming the argument. To call this macro from
    a symbolic macro, declare the attributes that pass them with `configurable = False`. The other
    arguments may stay configurable.

    When using ibazel, the devserver will automatically reload when the source files change. Note that
    ibazel does not work when using bazel `alias` targets, see https://github.com/bazelbuild/bazel-watcher/issues/100.

    Args:
        name: A unique name for this target.

        node_modules: Label pointing to the linked node_modules target where
            webpack is linked, e.g. `//:node_modules`.

            The following packages must be linked into the node_modules supplied:

                webpack, webpack-cli, webpack-dev-server

        entry_point: The point where to start the application bundling process.

            See https://webpack.js.org/concepts/entry-points/

            Only one of `entry_point` to `entry_points` must be specified.

            When set, it replaces the `entry` of `webpack_config` instead of being merged with it.

        entry_points: The map of entry points to bundle names.

            See https://webpack.js.org/concepts/entry-points/

            Only one of `entry_point` to `entry_points` must be specified.

            When set, it replaces the `entry` of `webpack_config` instead of being merged with it.

        webpack_config: Webpack configuration file. See https://webpack.js.org/configuration/.

            It may export a config object, a function `(env, argv)` returning one, a promise, or an array of
            these for a multi-compiler build. The Bazel defaults from the generated base config are merged into
            each config with [webpack-merge](https://github.com/survivejs/webpack-merge): values set in
            `webpack_config` take precedence, except that arrays (such as `resolveLoader.modules`) are concatenated
            with the defaults first.

        configure_mode: Configure mode by passing the `--mode` flag.

            The mode will be set to the value of the `mode` argument.

        configure_devtool: Configure `devtool` in the generated base webpack config.

            `devtool` is set to `eval` if the Bazel compilation mode is `fastbuild`, `eval-source-map` if the Bazel
            compilation mode is `dbg`, otherwise it is left unset.

            The configured value will be overridden if it is set in a supplied `webpack_config`.

            See https://bazel.build/docs/user-manual#compilation-mode for more info on how to configure the compilation mode.

        args: Additional arguments to pass to webpack.

            The `serve` command, the webpack config file (`--config`) and the mode (`--mode`) are
            automatically set.

        chdir: Working directory to run Webpack under.

            This is needed to workaround some buggy resolvers in webpack loaders, which assume that the
            node_modules tree is located in a parent of the working directory rather than a parent of
            the script with the require statement.

            Note that any relative paths in your configuration may need to be adjusted so they are
            relative to the new working directory.

            See also:
            https://github.com/aspect-build/rules_js/blob/main/docs/js_binary.md#js_binary-chdir

        data: Bundle and runtime dependencies of the program.

            Should include the `webpack_bundle` rule `srcs` and `deps`.

            The webpack config and entry_point[s] are automatically passed to data and should not be repeated.

        env: Environment variables of the action.

            Subject to `$(location)` and make variable expansion.

        mode: The mode to set in the generated base config.

        **kwargs: Additional arguments. See [js_run_devserver](https://github.com/aspect-build/rules_js/blob/main/docs/js_run_devserver.md).
    """
    if kwargs.pop("command", None):
        fail("command attribute is invalid in webpack_devserver. Use js_run_devserver directly instead.")
    if kwargs.pop("tool", None):
        fail("tool attribute is invalid in webpack_devserver. Use js_run_devserver directly instead.")

    for param, value in (
        ("chdir", chdir),
        ("configure_devtool", configure_devtool),
        ("configure_mode", configure_mode),
        ("entry_point", entry_point),
        ("entry_points", entry_points),
        ("env", env),
        ("mode", mode),
        ("node_modules", node_modules),
        ("webpack_config", webpack_config),
    ):
        require_plain(value, param, "webpack_devserver")

    unwind_chdir_prefix = ""
    if chdir:
        unwind_chdir_prefix = "/".join([".."] * len(chdir.split("/"))) + "/"

    webpack_configs = webpack_create_configs(
        name = name,
        entry_point = entry_point,
        entry_points = entry_points,
        webpack_config = webpack_config,
        chdir = chdir,
        entry_points_mandatory = False,  # devserver rule doesn't have outputs so entry points are not needed to predict output files
    )

    config_args = ["--config", "{}$(rootpath {})".format(unwind_chdir_prefix, webpack_configs.config)]

    webpack_binary_target = "{}_webpack_binary".format(name)

    webpack_binary(
        name = webpack_binary_target,
        node_modules = node_modules,
        additional_packages = ["webpack-cli", "webpack-dev-server"],
    )

    updated_env = dict(env)
    if configure_mode:
        updated_env["WEBPACK_MODE"] = mode

    final_env = select({
        Label("//webpack/private:compilation_mode_dbg"): updated_env | {"WEBPACK_DEVTOOL": "eval-source-map"},
        Label("//webpack/private:compilation_mode_opt"): updated_env,
        "//conditions:default": updated_env | {"WEBPACK_DEVTOOL": "eval"},
    }) if configure_devtool else updated_env

    js_run_devserver(
        name = name,
        tool = webpack_binary_target,
        args = ["serve"] + config_args + (["--mode", mode] if configure_mode else []) + args,
        data = data + webpack_configs.files + ([entry_point] if entry_point else []) + entry_points.keys(),
        chdir = chdir,
        env = final_env,
        **kwargs
    )
