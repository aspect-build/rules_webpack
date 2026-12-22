module.exports = [
  {
    name: 'good',
    entry: './index.js',
  },
  {
    name: 'broken',
    entry: './index.js',
    resolve: {
      symlinks: false,
    },
  },
]
