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

## Installation

Add to your `MODULE.bazel`:

```starlark
bazel_dep(name = "aspect_rules_webpack", version = "x.y.z")
```

See the [Bazel Central
Registry](https://registry.bazel.build/modules/aspect_rules_webpack) for the latest
version and the full setup snippet.

## Using webpack's built-in plugins

A `webpack_config` can require webpack itself to use its built-in plugins:

```js
const {DefinePlugin} = require('webpack')

module.exports = {
  plugins: [new DefinePlugin({VERSION: JSON.stringify('1.0.0')})],
}
```

`require('webpack')` resolves to the webpack linked in the `node_modules` given to `webpack_bundle`, the same copy that runs the build, so there is nothing else to declare. Don't link a second webpack for the config (for example from another `npm_link_all_packages`): plugins from a different copy can fail with `The 'compilation' argument must be an instance of Compilation`.
