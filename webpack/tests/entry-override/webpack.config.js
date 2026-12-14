// Regression test for https://github.com/aspect-build/rules_webpack/issues/145:
// entry_point and entry_points replace this entry instead of being merged
// with it. Paths are relative to the working directory (chdir).
module.exports = {
  mode: 'production',
  devtool: false,
  entry: {config: './config-entry.js'},
}
