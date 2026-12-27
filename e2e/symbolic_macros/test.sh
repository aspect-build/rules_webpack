#!/usr/bin/env bash
# Proves that webpack_bundle and webpack_devserver can be called from symbolic macros.
set -o errexit -o pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

# Every bazel invocation below gets the arguments given to this script.
script_args=("$@")
bazel() {
    command bazel "$1" "${script_args[@]}" "${@:2}"
}

message() {
    echo "###########################"
    echo "$1"
}

exit_with_message() {
    message "FAIL: $1"
    exit 1
}

scratch="select_errors"
trap 'rm -rf "$scratch"' EXIT

# Builds //<scratch>/<pkg>:app from the given BUILD file and expects it to fail with the given message.
expect_select_error() {
    local pkg="$scratch/$1"
    local build="$2"
    local expected="$3"
    mkdir -p "$pkg"
    echo "console.log('app')" > "$pkg/index.js"
    echo "$build" > "$pkg/BUILD.bazel"
    if bazel build "//$pkg:app" > "$pkg/log.txt" 2>&1; then
        exit_with_message "Expected //$pkg:app to fail with: $expected"
    fi
    if ! grep -qF "$expected" "$pkg/log.txt"; then
        cat "$pkg/log.txt" >&2
        exit_with_message "Expected the error for //$pkg:app to say: $expected"
    fi
}

# Succeeds when the Webpack action that the query selects runs as a worker; a failed query fails the test.
uses_worker() {
    local log="$scratch/aquery.txt"
    mkdir -p "$scratch"
    if ! bazel aquery "$@" > "$log" 2>&1; then
        cat "$log" >&2
        exit_with_message "Expected bazel aquery $* to succeed"
    fi
    grep -q 'supports-workers: 1' "$log"
}

message "Case 1: bundles and devserver declared by symbolic macros"
bazel test //... || exit_with_message "Case 1: Expected bazel test //... to pass"

message "Case 2: a configurable attribute of a symbolic macro is reported"
expect_select_error macro_attr '
load("//:configurable_defs.bzl", "configurable_app_bundle")

configurable_app_bundle(
    name = "app",
    entry_point = "index.js",
    node_modules = "//:node_modules",
)' 'webpack_bundle: `entry_point` cannot be a `select()`. If it comes from a symbolic macro, declare the attribute with `configurable = False`.'

message "Case 3: a select() in a BUILD file is reported"
expect_select_error direct_select '
load("@aspect_rules_webpack//webpack:defs.bzl", "webpack_bundle")

webpack_bundle(
    name = "app",
    entry_point = "index.js",
    node_modules = "//:node_modules",
    use_execroot_entry_point = select({"//conditions:default": False}),
)' 'webpack_bundle: `use_execroot_entry_point` cannot be a `select()`.'

message "Case 4: a configurable supports_workers is resolved per configuration"
if uses_worker 'mnemonic("Webpack", //:direct_workers)'; then
    exit_with_message "Case 4: Expected //:direct_workers not to use the worker by default"
fi
uses_worker --define=webpack_workers=1 'mnemonic("Webpack", //:direct_workers)' ||
    exit_with_message "Case 4: Expected //:direct_workers to use the worker with --define=webpack_workers=1"
uses_worker 'mnemonic("Webpack", //:app_worker)' ||
    exit_with_message "Case 4: Expected //:app_worker to use the worker"
if uses_worker 'mnemonic("Webpack", //:app)'; then
    exit_with_message "Case 4: Expected //:app not to use the worker"
fi

message "All tests have passed"
