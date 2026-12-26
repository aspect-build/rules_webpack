"""Symbolic macros that wrap the rules_webpack macros.

Symbolic macros require Bazel 8 or later.
"""

load("@aspect_rules_webpack//webpack:defs.bzl", "webpack_bundle", "webpack_devserver")

def _app_bundle_impl(name, visibility, entry_point, entry_points, node_modules, output_dir, srcs, supports_workers, webpack_config):
    webpack_bundle(
        name = name,
        entry_point = entry_point,
        entry_points = entry_points,
        node_modules = node_modules,
        output_dir = output_dir,
        srcs = srcs,
        supports_workers = supports_workers,
        visibility = visibility,
        webpack_config = webpack_config,
    )

app_bundle = macro(
    implementation = _app_bundle_impl,
    attrs = {
        "entry_point": attr.label(allow_files = True, configurable = False),
        "entry_points": attr.label_keyed_string_dict(allow_files = True, configurable = False),
        "node_modules": attr.label(configurable = False),
        "output_dir": attr.bool(default = False, configurable = False),
        "srcs": attr.label_list(allow_files = True),
        "supports_workers": attr.bool(default = False, configurable = False),
        "webpack_config": attr.label(allow_files = True, configurable = False),
    },
    doc = "Bundles entry points with webpack.",
)

def _app_devserver_impl(name, visibility, entry_point, node_modules, srcs, webpack_config):
    webpack_devserver(
        name = name,
        data = srcs,
        entry_point = entry_point,
        node_modules = node_modules,
        visibility = visibility,
        webpack_config = webpack_config,
    )

app_devserver = macro(
    implementation = _app_devserver_impl,
    attrs = {
        "entry_point": attr.label(allow_files = True, configurable = False),
        "node_modules": attr.label(configurable = False),
        "srcs": attr.label_list(allow_files = True),
        "webpack_config": attr.label(allow_files = True, configurable = False),
    },
    doc = "Serves an entry point with webpack-dev-server.",
)
