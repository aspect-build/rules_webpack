// A multi-compiler config: entry_point replaces the entry of each config, and
// each config keeps its own output filename.
module.exports = [
  {
    name: 'a',
    mode: 'production',
    devtool: false,
    entry: {a: './config-entry.js'},
    output: {filename: '[name].a.js'},
  },
  {
    name: 'b',
    mode: 'production',
    devtool: false,
    entry: {b: './config-entry.js'},
    output: {filename: '[name].b.js'},
  },
]
