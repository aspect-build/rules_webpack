// Regression test for https://github.com/aspect-build/rules_webpack/issues/83:
// a config can use the plugins that ship with webpack. `require('webpack')`
// must resolve to the same webpack that runs the build, or webpack rejects the
// plugin's compilation.
const {DefinePlugin, SourceMapDevToolPlugin} = require('webpack')

module.exports = {
  mode: 'production',
  devtool: false,
  plugins: [
    new DefinePlugin({BUILT_WITH: JSON.stringify('webpack')}),
    new SourceMapDevToolPlugin({filename: '[file].map'}),
  ],
}
