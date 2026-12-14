set -o errexit

cd $( dirname -- "$BASH_SOURCE"; )

message() {
    echo "###########################"
    echo "$1"
}

exit_with_message() {
    message "FAIL: $1"
    exit 1
}

message "Case 1: Test passes"
bazel test "$@" //... || exit_with_message "Case 1: Expected bazel test //... to pass"


message "Case 2: Warmed up worker caughts changes"
cp ./module.js ./module.js.bk
cp ./expected.js_ ./expected.js_.bk
cp -r ./expected_multi ./expected_multi.bk

trap "mv ./module.js.bk ./module.js && mv ./expected.js_.bk ./expected.js_ && rm -rf ./expected_multi && mv ./expected_multi.bk ./expected_multi" EXIT

echo console.log\(\"$(date)\"\) > ./module.js
bazel test "$@" //:write_bundle_0_test && exit_with_message "Case 2: Expected //:write_bundle_0_test to fail because bundle should differ after the change."
bazel test "$@" //:write_bundle_1_test && exit_with_message "Case 2: Expected //:write_bundle_1_test to fail because multi_bundle should differ after the change."
bazel run "$@" //:write_bundle
bazel test "$@" //...


message "All tests have passed"
