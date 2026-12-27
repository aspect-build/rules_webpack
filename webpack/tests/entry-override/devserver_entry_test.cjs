const assert = require('assert')
const { spawnSync } = require('child_process')
const fs = require('fs')
const os = require('os')
const path = require('path')

const webpackBin = path.resolve(process.argv[2])
const outDir = fs.mkdtempSync(
  path.join(process.env.TEST_TMPDIR || os.tmpdir(), 'rules-webpack-devserver-')
)

const result = spawnSync(
  webpackBin,
  ['--config', 'devserver.webpack.config.cjs', '--output-path', outDir],
  {
    cwd: __dirname,
    encoding: 'utf8',
    shell: process.platform === 'win32',
  }
)
assert.ifError(result.error)
assert.strictEqual(
  result.status,
  0,
  `webpack failed:\n${result.stdout || ''}\n${result.stderr || ''}`
)
assert.deepStrictEqual(
  fs.readdirSync(outDir).sort(),
  ['devserver.js'],
  'the config webpack_devserver generates bundles its entry_point in place of the entry of webpack_config'
)
