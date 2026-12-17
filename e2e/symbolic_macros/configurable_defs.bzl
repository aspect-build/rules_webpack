"""A symbolic macro that passes a configurable attribute to webpack_bundle.

test.sh builds a target from it to check which attribute webpack_bundle reports.
"""

load("@aspect_rules_webpack//webpack:defs.bzl", "webpack_bundle")

def _configurable_app_bundle_impl(name, visibility, entry_point, node_modules):
    webpack_bundle(
        name = name,
        entry_point = entry_point,
        node_modules = node_modules,
        visibility = visibility,
    )

configurable_app_bundle = macro(
    implementation = _configurable_app_bundle_impl,
    attrs = {
        "entry_point": attr.label(allow_files = True),
        "node_modules": attr.label(configurable = False),
    },
)
