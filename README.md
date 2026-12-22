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

## Rspack support

This ruleset supports [Rspack](https://rspack.rs/) as a drop-in alternative to webpack.
Set `bundler = "rspack"` on `webpack_bundle` or `webpack_devserver`:

```python
webpack_bundle(
    name = "bundle",
    bundler = "rspack",
    entry_point = "index.js",
    node_modules = "//:node_modules",
    webpack_config = ":rspack.config.js",
)
```

Your `node_modules` must include `@rspack/core` and `@rspack/cli` (plus `@rspack/dev-server` for `webpack_devserver` on rspack 2.x, where it is a peer dependency).

**Config merging:** like with webpack, the generated config loads your
`webpack_config` (with the rspack CLI) and merges the Bazel defaults into it, so
your settings win. The merge uses `webpack-merge`, so add it to `node_modules`
when you pass a `webpack_config`. Tested with rspack 2.x; 1.x works too.

## Installation

Add to your `MODULE.bazel`:

```starlark
bazel_dep(name = "aspect_rules_webpack", version = "x.y.z")
```

See the [Bazel Central
Registry](https://registry.bazel.build/modules/aspect_rules_webpack) for the latest
version and the full setup snippet.
