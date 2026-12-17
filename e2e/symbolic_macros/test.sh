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

message "Case 1: bundles and devserver declared by symbolic macros"
bazel test //... || exit_with_message "Case 1: Expected bazel test //... to pass"

message "Case 2: a configurable attribute is reported"
scratch="configurable_attr"
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch"
echo "console.log('app')" > "$scratch/index.js"
cat > "$scratch/BUILD.bazel" <<'BUILD'
load("//:configurable_defs.bzl", "configurable_app_bundle")

configurable_app_bundle(
    name = "app",
    entry_point = "index.js",
    node_modules = "//:node_modules",
)
BUILD
if bazel build "//$scratch:app" > "$scratch/log.txt" 2>&1; then
    exit_with_message "Case 2: Expected the build to fail because entry_point arrives as a select."
fi
if ! grep -q 'webpack_bundle: `entry_point` must not be configurable' "$scratch/log.txt"; then
    cat "$scratch/log.txt" >&2
    exit_with_message "Case 2: Expected the error to say that entry_point must not be configurable."
fi

message "All tests have passed"
