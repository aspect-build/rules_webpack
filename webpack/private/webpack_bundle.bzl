"""Webpack bundle producing rule definition."""

load("@aspect_rules_js//js:defs.bzl", "js_binary")
load("@aspect_rules_js//js:libs.bzl", "js_binary_lib", "js_lib_helpers")
load("@aspect_rules_js//js:providers.bzl", "JsInfo", "js_info")
load("@bazel_lib//lib:copy_file.bzl", "copy_file")
load("@bazel_lib//lib:copy_to_bin.bzl", "COPY_FILE_TO_BIN_TOOLCHAINS", "copy_files_to_bin_actions")
load("@bazel_lib//lib:expand_make_vars.bzl", "expand_locations", "expand_variables")
load("@bazel_lib//lib:paths.bzl", "relative_file", "to_rlocation_path")
load("@bazel_skylib//lib:paths.bzl", "paths")
load(":rspack_binary.bzl", "rspack_binary")
load(":webpack_binary.bzl", "webpack_binary")
load(":webpack_create_configs.bzl", "webpack_create_configs")

_attrs = {
    "args": attr.string_list(
        default = [],
    ),
    "srcs": attr.label_list(
        # Don't constrain the filenames as sources could be json, svg, etc...
        allow_files = True,
    ),
    "deps": attr.label_list(
        allow_files = True,
        providers = [JsInfo],
    ),
    "chdir": attr.string(),
    "data": attr.label_list(
        allow_files = True,
    ),
    "env": attr.string_dict(),
    "output_dir": attr.bool(),
    "entry_points": attr.label_keyed_string_dict(
        allow_files = True,
    ),
    "supports_workers": attr.bool(),
    "webpack_exec_cfg": attr.label(
        executable = True,
        cfg = "exec",
    ),
    "webpack_target_cfg": attr.label(
        executable = True,
        cfg = "target",
    ),
    "webpack_worker_exec_cfg": attr.label(
        doc = "",
        executable = True,
        cfg = "exec",
    ),
    "webpack_worker_target_cfg": attr.label(
        doc = "",
        executable = True,
        cfg = "target",
    ),
    "webpack_config_entry": attr.label(
        allow_single_file = True,
        doc = "Internal use only: the generated config passed to webpack, which loads the user's config, if any",
    ),
    "webpack_configs": attr.label_list(
        allow_files = True,
        doc = "Internal use only: all config files needed by webpack",
        providers = [JsInfo],
    ),
    "use_execroot_entry_point": attr.bool(
        default = True,
    ),
    "configure_mode": attr.bool(default = True),
    "configure_devtool": attr.bool(default = True),
    "_worker_js": attr.label(
        allow_single_file = True,
        default = "@aspect_rules_js//js/private/worker:worker.js",
    ),
}

def _outs(entry_points, output_dir):
    """Supply some labelled outputs in the common case of a single entry point"""
    result = {}
    entry_point_outs = entry_points.values()
    if output_dir:
        return {}
    else:
        if len(entry_point_outs) > 1:
            fail("Multiple entry points require that output_dir be set")
        out = entry_point_outs[0]

        # TODO: accept other extensions to be output
        result[out] = out + ".js"
    return result

def _bin_path(file):
    """Path to a file within the output tree (bazel-out/<cfg>/bin)."""
    if file.short_path.startswith("../"):
        return "external/" + file.short_path[3:]
    return file.short_path

def _relpath(ctx, file):
    """Path from the working directory to a given file object"""
    if type(file) != "File":
        fail("Expected {} to be of type File, not {}".format(file, type(file)))
    bin_path = _bin_path(file)
    if not ctx.attr.chdir:
        return bin_path
    return relative_file(bin_path, paths.join(ctx.attr.chdir, "_"))

def _impl(ctx):
    output_sources = [getattr(ctx.outputs, o) for o in dir(ctx.outputs)]

    inputs = []

    # See CLI documentation at https://webpack.js.org/api/cli/
    args = ctx.actions.args()

    if ctx.file.webpack_config_entry:
        args.add_all(["--config", _relpath(ctx, ctx.file.webpack_config_entry)])
    inputs.extend(ctx.files.webpack_configs)

    if ctx.attr.output_dir:
        output_sources = [ctx.actions.declare_directory(ctx.attr.name)]
        args.add_all(["--output-path", _relpath(ctx, output_sources[0])])
    else:
        # trim suffix "bundle.js" so that webpack is given a directory to write into
        args.add_all(["--output-path", paths.dirname(_relpath(ctx, output_sources[0]))])

    env = {}

    # Read this environment variable so that tests can use it to invalidate the
    # build action.
    invalidate = ctx.configuration.default_shell_env.get("WEBPACK_BUNDLE_PATH_MAPPING_TEST_INVALIDATE")
    if invalidate != None:
        env["WEBPACK_BUNDLE_PATH_MAPPING_TEST_INVALIDATE"] = invalidate

    if ctx.attr.use_execroot_entry_point:
        env["JS_BINARY__USE_EXECROOT_ENTRY_POINT"] = "1"
    if ctx.attr.chdir:
        env["JS_BINARY__CHDIR"] = ctx.attr.chdir
    entry_points_srcs = ctx.attr.entry_points.keys()

    # Location and Make variable expansion can reference paths that aren't path mapped, so we can
    # only use path mapping if none of the `env` values actually expanded to something different.
    can_path_map = True
    for (key, value) in ctx.attr.env.items():
        expanded = " ".join([
            expand_variables(ctx, exp, attribute_name = "env")
            for exp in expand_locations(ctx, value, entry_points_srcs + ctx.attr.srcs + ctx.attr.deps + ctx.attr.data).split(" ")
        ])
        can_path_map = can_path_map and expanded == value
        env[key] = expanded

    compilation_mode = ctx.var["COMPILATION_MODE"]
    if ctx.attr.configure_mode:
        env["WEBPACK_MODE"] = "production" if compilation_mode == "opt" else "development"
    if ctx.attr.configure_devtool:
        if compilation_mode == "fastbuild":
            env["WEBPACK_DEVTOOL"] = "eval"
        elif compilation_mode == "dbg":
            env["WEBPACK_DEVTOOL"] = "eval-source-map"

    # Add user specified arguments after rule supplied arguments
    args.add_all(ctx.attr.args)

    executable = ctx.executable.webpack_exec_cfg
    execution_requirements = {}
    if can_path_map:
        execution_requirements["supports-path-mapping"] = "1"

    no_copy_bin_inputs = []
    if ctx.attr.supports_workers:
        executable = ctx.executable.webpack_worker_exec_cfg
        execution_requirements["supports-workers"] = str(int(ctx.attr.supports_workers))

        if ctx.attr.use_execroot_entry_point:
            no_copy_bin_inputs.append(ctx.file._worker_js)
            env["JS_BINARY__ALLOW_EXECROOT_ENTRY_POINT_WITH_NO_COPY_DATA_TO_BIN"] = "1"
            worker_dir = paths.join(ctx.bin_dir.path, ctx.label.workspace_root, ctx.label.package)
            worker_rel = relative_file(ctx.file._worker_js.path, paths.join(worker_dir, "_"))
        else:
            worker_dir = paths.join(ctx.label.workspace_name or ctx.workspace_name, ctx.label.package)
            worker_rel = relative_file(to_rlocation_path(ctx, ctx.file._worker_js), paths.join(worker_dir, "_"))
        env["RULES_JS_WORKER"] = worker_rel if worker_rel.startswith(".") else "./" + worker_rel

        # Set to use a multiline param-file for worker mode
        args.use_param_file("@%s", use_always = True)
        args.set_param_file_format("multiline")

    webpack_runfiles = depset()
    if ctx.attr.use_execroot_entry_point:
        # Hoist all webpack runfiles to inputs when running from execroot. This is similar
        # to what is done in js_run_binary:
        # https://github.com/aspect-build/rules_js/blob/67c982afd42de970d6356c4ba2989987a10c5086/js/private/js_run_binary.bzl#L306
        webpack_runfiles_inputs = [ctx.attr.webpack_target_cfg]
        if ctx.attr.supports_workers:
            webpack_runfiles_inputs.append(ctx.attr.webpack_worker_target_cfg)
        webpack_runfiles = js_lib_helpers.gather_runfiles(
            ctx = ctx,
            sources = [],
            data = webpack_runfiles_inputs,
            deps = [],
        ).files

    inputs.extend(ctx.files.srcs)
    inputs.extend(ctx.files.deps)
    inputs.extend(ctx.files.entry_points)
    inputs = depset(
        copy_files_to_bin_actions(ctx, inputs) + no_copy_bin_inputs,
        transitive = [webpack_runfiles] + [js_lib_helpers.gather_files_from_js_infos(
            targets = ctx.attr.srcs + ctx.attr.deps + ctx.attr.webpack_configs,
            include_sources = True,
            include_types = False,
            include_transitive_sources = True,
            include_transitive_types = False,
            include_npm_sources = True,
        )],
    )

    js_binary_lib.run_binary_action(
        ctx = ctx,
        progress_message = "Running Webpack [Webpack]",
        executable = executable,
        inputs = inputs,
        outputs = output_sources,
        arguments = [args],
        mnemonic = "Webpack",
        execution_requirements = execution_requirements,
        env = env,
    )

    # If a subset of linked npm dependencies are not bundled, it is up to the user to re-specify
    # these in `data` if they are runtime dependencies to progagate to binary rules or `srcs` if
    # they are to be propagated to downstream build targets.
    npm_sources = js_lib_helpers.gather_npm_sources(
        srcs = ctx.attr.srcs,
        deps = [],
    )
    npm_package_store_infos = js_lib_helpers.gather_npm_package_store_infos(
        targets = ctx.attr.data,
    )

    output_sources_depset = depset(output_sources)

    runfiles = js_lib_helpers.gather_runfiles(
        ctx = ctx,
        sources = output_sources_depset,
        data = ctx.attr.data,
        # Since we're bundling, we don't propagate any transitive runfiles from dependencies
        deps = [],
    )

    return [
        js_info(
            target = ctx.label,
            sources = output_sources_depset,
            types = depset(),  # webpack does not emit types directly
            # Since we're bundling, don't propogate any transitive sources or declarations since sources
            # are typically bundled into the output.
            transitive_sources = output_sources_depset,
            transitive_types = depset(),
            npm_sources = npm_sources,
            npm_package_store_infos = npm_package_store_infos,
        ),
        DefaultInfo(
            files = output_sources_depset,
            runfiles = runfiles,
        ),
    ]

# Expose a lib here as private API; not intending be exported as public API so we're not bound
# to semver for breaking changes at this level
lib = struct(
    implementation = _impl,
    attrs = _attrs,
    outputs = _outs,
    toolchains = COPY_FILE_TO_BIN_TOOLCHAINS,
)

_webpack_bundle = rule(
    implementation = lib.implementation,
    attrs = lib.attrs,
    outputs = lib.outputs,
    toolchains = lib.toolchains,
    doc = "",
)

def webpack_bundle(
        name,
        node_modules,
        srcs = [],
        args = [],
        deps = [],
        chdir = None,
        data = [],
        env = {},
        output_dir = False,
        entry_point = None,
        entry_points = {},
        webpack_config = None,
        configure_mode = True,
        configure_devtool = True,
        use_execroot_entry_point = None,
        supports_workers = False,
        bundler = "webpack",
        **kwargs):
    """Runs the webpack-cli, or the rspack CLI, under bazel

    Args:
        name: A unique name for this target.

        node_modules: Label pointing to the linked node_modules target where
            webpack is linked, e.g. `//:node_modules`.

            The following packages must be linked into the node_modules supplied:

                webpack, webpack-cli

            With `bundler = "rspack"`:

                @rspack/core, @rspack/cli, and webpack-merge if `webpack_config` is set

        srcs: Non-entry point JavaScript source files from the workspace.

            You must not repeat file(s) passed to entry_point/entry_points.

        args: Command line arguments to pass to Webpack.

            These argument passed on the command line before arguments that are added by the rule.
            Run `bazel` with `--subcommands` to see what Webpack CLI command line was invoked.

            See the [Webpack CLI docs](https://webpack.js.org/api/cli/) for a complete list of supported arguments.

        deps: Runtime dependencies which may be loaded during compilation.

        chdir: Working directory to run Webpack under.

            This is needed to workaround some buggy resolvers in webpack loaders, which assume that the
            node_modules tree is located in a parent of the working directory rather than a parent of
            the script with the require statement.

            Note that any relative paths in your configuration may need to be adjusted so they are
            relative to the new working directory.

            See also:
            https://github.com/aspect-build/rules_js/blob/main/docs/js_binary.md#js_binary-chdir

        data: Runtime dependencies to include in binaries/tests that depend on this target.

            The transitive npm dependencies, transitive sources, default outputs and runfiles of targets in the `data` attribute
            are added to the runfiles of this target. They should appear in the '*.runfiles' area of any executable which has
            a runtime dependency on this target.

        env: Environment variables of the action.

            Subject to `$(location)` and make variable expansion.

        output_dir: If True, webpack produces an output directory containing all output files.

        entry_point: The point where to start the application bundling process.

            See https://webpack.js.org/concepts/entry-points/

            Exactly one of `entry_point` to `entry_points` must be specified if `output_dir` is `False`.

        entry_points: The map of entry points to bundle names.

            See https://webpack.js.org/concepts/entry-points/

            Exactly one of `entry_point` to `entry_points` must be specified if `output_dir` is `False`.

        webpack_config: Webpack configuration file.

            It may export a config object, a function `(env, argv)` returning one, a promise, or an array of
            these for a multi-compiler build. The Bazel defaults from the generated base config are merged into
            each config with [webpack-merge](https://github.com/survivejs/webpack-merge): values set in
            `webpack_config` take precedence, except that arrays (such as `resolveLoader.modules`) are concatenated
            with the defaults first.

            See https://webpack.js.org/configuration/

        configure_mode: Configure `mode` in the generated base webpack config.

            `mode` is set to `production` if the Bazel compilation mode is `opt` otherwise it is set to `development`.

            The configured value will be overridden if it is set in a supplied `webpack_config`.

            See https://bazel.build/docs/user-manual#compilation-mode for more info on how to configure the compilation mode.

        configure_devtool: Configure `devtool` in the generated base webpack config.

            `devtool` is set to `eval` if the Bazel compilation mode is `fastbuild`, `eval-source-map` if the Bazel
            compilation mode is `dbg`, otherwise it is left unset.

            The configured value will be overridden if it is set in a supplied `webpack_config`.

            See https://bazel.build/docs/user-manual#compilation-mode for more info on how to configure the compilation mode.

        use_execroot_entry_point: Use the `entry_point` script of the `webpack` `js_binary` that is in the execroot output tree instead of the copy that is in runfiles.

            When set, runfiles are hoisted to the target platform when this is configured and included as target
            platform execroot inputs to the action. The main advantage is that this results in the Webpack config files
            being placed adjacent to where the outputs will go. However, a significant downside is that the configs and
            their dependencies are technically built for the wrong platform--the target platform is generally not the
            same as the exec platform, and may be radically different in some cases. We therefore recommend setting this
            to False.

            If not set, the global default from the `@aspect_rules_js//js:use_execroot_entry_point` build flag is used.
            Set `--@aspect_rules_js//js:use_execroot_entry_point=False` to turn this off by default for all targets in
            the build.

            See https://github.com/aspect-build/rules_js/blob/main/docs/use_execroot_entry_point.md for more
            information.

        supports_workers: Experimental! Use only with caution.

            Allows you to enable the Bazel Worker strategy for this library.

        bundler: The bundler to run, `"webpack"` (default) or `"rspack"`.

            Rspack runs with the same generated config: it loads `webpack_config` with the rspack CLI and
            merges the Bazel defaults into it with `webpack-merge`, which must then be linked into
            `node_modules`. Tested with rspack 2.x; 1.x works too.

        **kwargs: Additional arguments
    """

    if bundler not in ["webpack", "rspack"]:
        fail("bundler must be \"webpack\" or \"rspack\", got: {}".format(bundler))

    webpack_configs = webpack_create_configs(
        name = name,
        entry_point = entry_point,
        entry_points = entry_points,
        webpack_config = webpack_config,
        chdir = chdir,
        entry_points_mandatory = not output_dir,
        bundler = bundler,
    )

    # When use_execroot_entry_point is disabled, we use Webpack configs in the
    # runfiles, which requires baking the command-line arguments into the
    # binary. Otherwise, we pass the configs to the _webpack_bundle rule and
    # let it handle them.
    binary_args_runfiles = ["--config", "$$RUNFILES_DIR/$(rlocationpath %s)" % webpack_configs.config]

    _flag = Label("@aspect_rules_js//js:_use_execroot_entry_point_true")

    if use_execroot_entry_point == None:
        binary_args = select({_flag: [], "//conditions:default": binary_args_runfiles})
        configs_for_webpack_bundle_rule = select({_flag: webpack_configs.files, "//conditions:default": []})
        config_entry_for_webpack_bundle_rule = select({_flag: webpack_configs.config, "//conditions:default": None})
        effective_use_execroot = select({_flag: True, "//conditions:default": False})
    elif use_execroot_entry_point:
        binary_args = []
        configs_for_webpack_bundle_rule = webpack_configs.files
        config_entry_for_webpack_bundle_rule = webpack_configs.config
        effective_use_execroot = True
    else:
        binary_args = binary_args_runfiles
        configs_for_webpack_bundle_rule = []
        config_entry_for_webpack_bundle_rule = None
        effective_use_execroot = False

    webpack_binary_target = "_{}_webpack_binary".format(name)
    if bundler == "rspack":
        rspack_binary(
            name = webpack_binary_target,
            node_modules = node_modules,
            additional_packages = ["@rspack/cli"] + (["webpack-merge"] if webpack_config else []),
            data = webpack_configs.files,
            fixed_args = binary_args,
        )
    else:
        webpack_binary(
            name = webpack_binary_target,
            node_modules = node_modules,
            additional_packages = ["webpack-cli"],
            data = webpack_configs.files,
            fixed_args = binary_args,
        )

    webpack_worker_binary_target = None
    if supports_workers and bundler == "rspack":
        webpack_worker_binary_target = "_{}_webpack_worker_binary".format(name)
        copy_file(
            name = "_{}_copy_webpack_worker".format(name),
            src = Label("//webpack/private:rspack_worker.js"),
            out = "_{}_webpack_worker.js".format(name),
        )
        copy_file(
            name = "_{}_copy_bundler_worker".format(name),
            src = Label("//webpack/private:bundler_worker.js"),
            out = "_{}_bundler_worker.js".format(name),
        )
        js_binary(
            name = webpack_worker_binary_target,
            data = [
                "{}/@rspack/core".format(node_modules),
                "{}/@rspack/cli".format(node_modules),
                "_{}_bundler_worker.js".format(name),
                Label("@aspect_rules_js//js/private/worker:worker.js"),
            ] + (["{}/webpack-merge".format(node_modules)] if webpack_config else []) + webpack_configs.files,
            copy_data_to_bin = False,
            entry_point = "_{}_webpack_worker.js".format(name),
            fixed_args = binary_args,
            visibility = ["//visibility:public"],
        )
    elif supports_workers:
        webpack_worker_binary_target = "_{}_webpack_worker_binary".format(name)
        copy_file(
            name = "_{}_copy_webpack_worker".format(name),
            src = Label("//webpack/private:webpack_worker.js"),
            out = "_{}_webpack_worker.js".format(name),
        )
        js_binary(
            name = webpack_worker_binary_target,
            data = [
                "{}/webpack".format(node_modules),
                "{}/webpack-cli".format(node_modules),
                "{}/webpack-dev-server".format(node_modules),
                Label("@aspect_rules_js//js/private/worker:worker.js"),
            ] + webpack_configs.files,
            copy_data_to_bin = False,
            entry_point = "_{}_webpack_worker.js".format(name),
            fixed_args = binary_args,
            visibility = ["//visibility:public"],
        )

    _webpack_bundle(
        name = name,
        webpack_config_entry = config_entry_for_webpack_bundle_rule,
        webpack_configs = configs_for_webpack_bundle_rule,
        srcs = srcs,
        args = args,
        deps = deps,
        chdir = chdir,
        data = data,
        env = env,
        output_dir = output_dir,
        entry_points = {entry_point: name} if entry_point else entry_points,
        configure_mode = configure_mode,
        configure_devtool = configure_devtool,
        webpack_exec_cfg = webpack_binary_target,
        webpack_target_cfg = webpack_binary_target,
        webpack_worker_exec_cfg = webpack_worker_binary_target,
        webpack_worker_target_cfg = webpack_worker_binary_target,
        use_execroot_entry_point = effective_use_execroot,
        supports_workers = supports_workers,
        **kwargs
    )
