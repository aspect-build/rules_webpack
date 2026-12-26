# Bazel rules for webpack

> [!NOTE]
> This repository uses the [Aspect CLI](https://github.com/aspect-build/aspect-cli) for CI and local development.
> See the [docs](https://docs.aspect.build/cli/overview) and [install instructions](https://docs.aspect.build/cli/install) to get started.

Note this repository is in early development and may still have breaking changes going forward.

Ask in #javascript in slack.bazel.build if you'd like to contribute.

_Need help?_ This ruleset has support provided by https://aspect.build/services.

## API documentation

- [webpack](https://github.com/aspect-build/rules_webpack/blob/main/docs/rules.md#webpack_bundle)
- [webpack-devserver](https://github.com/aspect-build/rules_webpack/blob/main/docs/rules.md#webpack_devserver)

## Calling the macros from a symbolic macro

`webpack_bundle` and `webpack_devserver` can be called from a
[symbolic macro](https://bazel.build/extend/macros#symbolic_macros) of your own:

```starlark
def _app_bundle_impl(name, visibility, entry_point, node_modules, srcs, supports_workers):
    webpack_bundle(
        name = name,
        entry_point = entry_point,
        node_modules = node_modules,
        srcs = srcs,
        supports_workers = supports_workers,
        visibility = visibility,
    )

app_bundle = macro(
    implementation = _app_bundle_impl,
    attrs = {
        "entry_point": attr.label(allow_files = True, configurable = False),
        "node_modules": attr.label(configurable = False),
        "srcs": attr.label_list(allow_files = True),
        "supports_workers": attr.bool(default = False, configurable = False),
    },
)
```

A symbolic macro wraps a configurable attribute in a `select`, which these macros cannot read
where they derive their targets and arguments. Declare with `configurable = False` the attributes
that the documentation of each macro lists; the macro fails with a message naming the attribute
otherwise. The other attributes, such as `srcs` and `data`, may stay configurable.
`supports_workers` may stay configurable too, but then the worker binary is declared in every
configuration, so `webpack-dev-server` has to be linked into `node_modules`, as with
`supports_workers = True`. Pass the
macro's `visibility` on to the target: without an explicit `visibility`, a target created inside a
symbolic macro is only visible to the package that defines the macro, not to the package that calls
it.

Output files follow the naming rules as well. Inside a symbolic macro named `app`, the bundle names
given to `entry_points` have to start with `app` (`{"index.js": "app_main"}`), or you set
`output_dir = True` and name them as you like.

## Installation

Add to your `MODULE.bazel`:

```starlark
bazel_dep(name = "aspect_rules_webpack", version = "x.y.z")
```

See the [Bazel Central
Registry](https://registry.bazel.build/modules/aspect_rules_webpack) for the latest
version and the full setup snippet.
