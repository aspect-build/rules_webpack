const assert = require('assert')
const { spawnSync } = require('child_process')
const fs = require('fs')
const os = require('os')
const path = require('path')

const webpackBin = path.resolve(process.argv[2])
const testDir = __dirname
const tmpRoot = fs.mkdtempSync(
  path.join(process.env.TEST_TMPDIR || os.tmpdir(), 'rules-webpack-symlinks-')
)

function runWebpack(configFile, extraArgs = []) {
  const outDir = fs.mkdtempSync(path.join(tmpRoot, 'out-'))
  const result = spawnSync(
    webpackBin,
    ['--config', configFile, '--output-path', outDir, ...extraArgs],
    {
      cwd: testDir,
      encoding: 'utf8',
      shell: process.platform === 'win32',
    }
  )
  assert.ifError(result.error)
  return {
    status: result.status,
    output: `${result.stdout || ''}\n${result.stderr || ''}`,
  }
}

// Configs with no runtime transitive dependencies (e.g. js-yaml) still
// compile when symlinks: false is set, while emitting a clear warning.
const warnOnlyCases = [
  {
    name: 'simple object config with resolve.symlinks: false',
    config: 'symlinks_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.symlinks_false.js',
      'sets resolve.symlinks to false',
      'rules_webpack requires symlink resolution',
    ],
  },
  {
    name: 'config with resolveLoader.symlinks: false',
    config: 'loader_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.loader_false.js',
      'sets resolveLoader.symlinks to false',
      'rules_webpack requires symlink resolution',
    ],
  },
  {
    name: 'config with resolveLoader.byDependency.commonjs.symlinks: false',
    config: 'loader_by_dependency_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.loader_by_dependency_false.js',
      'sets resolveLoader.byDependency.commonjs.symlinks to false',
      'rules_webpack requires symlink resolution',
    ],
  },
  {
    name: 'function config returning resolve.symlinks: false',
    config: 'fn_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.fn_false.js',
      'sets resolve.symlinks to false',
    ],
  },
  {
    name: 'async function config returning resolve.symlinks: false',
    config: 'async_fn_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.async_fn_false.js',
      'sets resolve.symlinks to false',
    ],
  },
  {
    name: 'multi-config array with named offending config',
    config: 'multi_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.multi_false.js',
      'in config "broken"',
      'sets resolve.symlinks to false',
    ],
  },
  {
    name: 'multi-config array with unnamed offending config',
    config: 'multi_unnamed_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.multi_unnamed_false.js',
      'in config[1]',
      'sets resolve.symlinks to false',
    ],
  },
  {
    name: 'config inheriting resolve.symlinks: false via extends',
    config: 'extends_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.extends_false.js',
      'sets resolve.symlinks to false',
    ],
  },
]

for (const tc of warnOnlyCases) {
  const { status, output } = runWebpack(tc.config)
  assert.strictEqual(
    status,
    0,
    `${tc.name}: expected webpack to still compile with a warning (exit code 0), got ${status}.\nOutput:\n${output}`
  )
  for (const snippet of tc.expected) {
    assert.ok(
      output.includes(snippet),
      `${tc.name}: expected output to contain ${JSON.stringify(
        snippet
      )}.\nOutput:\n${output}`
    )
  }
  console.log(`PASS: ${tc.name}`)
}

// Configs importing a package with runtime transitive dependencies (sass ->
// immutable) fail module resolution under rules_js when symlinks: false is
// set, and the warning points directly to the offending option.
const transitiveFailureCases = [
  {
    name: 'transitive dependency fails with resolve.symlinks: false and warns',
    config: 'transitive_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.transitive_false.js',
      'sets resolve.symlinks to false',
      'Module not found',
    ],
  },
  {
    name: 'transitive dependency fails with resolve.byDependency.*.symlinks: false and warns',
    config: 'by_dependency_false.webpack.config.cjs',
    expected: [
      'Warning: webpack configuration',
      'webpack.config.by_dependency_false.js',
      'sets resolve.byDependency.esm.symlinks to false',
      'sets resolve.byDependency.commonjs.symlinks to false',
      'Module not found',
    ],
  },
]

for (const tc of transitiveFailureCases) {
  const { status, output } = runWebpack(tc.config)
  assert.notStrictEqual(
    status,
    0,
    `${tc.name}: expected webpack to fail module resolution, got exit code 0.\nOutput:\n${output}`
  )
  for (const snippet of tc.expected) {
    assert.ok(
      output.includes(snippet),
      `${tc.name}: expected output to contain ${JSON.stringify(
        snippet
      )}.\nOutput:\n${output}`
    )
  }
  console.log(`PASS: ${tc.name}`)
}

{
  const { status, output } = runWebpack('multi_false.webpack.config.cjs', [
    '--config-name',
    'good',
  ])
  assert.strictEqual(
    status,
    0,
    `multi-config with --config-name good: expected exit code 0, got ${status}.\nOutput:\n${output}`
  )
  assert.ok(
    !output.includes('sets resolve.symlinks to false'),
    `multi-config with --config-name good: expected no symlinks warning.\nOutput:\n${output}`
  )
  console.log('PASS: multi-config selecting valid config with --config-name')
}

{
  const { status, output } = runWebpack('multi_false.webpack.config.cjs', [
    '--config-name',
    'broken',
  ])
  assert.strictEqual(
    status,
    0,
    `multi-config with --config-name broken: expected exit code 0 with warning, got ${status}.\nOutput:\n${output}`
  )
  assert.ok(
    output.includes('in config "broken"') &&
      output.includes('sets resolve.symlinks to false'),
    `multi-config with --config-name broken: unexpected output.\nOutput:\n${output}`
  )
  console.log(
    'PASS: multi-config selecting offending config with --config-name'
  )
}
