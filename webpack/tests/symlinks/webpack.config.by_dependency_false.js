module.exports = {
  mode: 'development',
  target: 'node',
  resolve: {
    byDependency: {
      esm: {
        symlinks: false,
      },
      commonjs: {
        symlinks: false,
      },
    },
  },
}
