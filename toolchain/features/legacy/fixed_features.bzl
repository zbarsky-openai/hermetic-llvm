"""Share trailing flag templates across runtime stages and link modes."""

load("@bazel_features//:features.bzl", "bazel_features")
load("@rules_cc//cc/toolchains:feature_set.bzl", "cc_feature_set")
load("@with_cfg.bzl", "with_cfg")

# Use the ordinary program defaults. Preserve other settings, including the
# compiler options that tools attached by aspects may use.
_shared_flags = (
    with_cfg(cc_feature_set)
        .set(Label("//toolchain:runtime_stage"), "complete")
        .set(Label("//runtimes:linkmode"), "dynamic")
        .build()[0]
) if bazel_features.rules.rule_extension_apis_available else None

def legacy_feature_sets(name, toolchain_set, prefix, shared_flags):
    """Declares the sets for custom and built-in toolchains.

    Args:
      name: Public set that downstream toolchains can combine with other features.
      toolchain_set: Set used by LLVM's cc_toolchain constructor.
      prefix: Features to configure in the caller's configuration.
      shared_flags: Trailing features independent of runtime stage and linkage.
    """

    # A custom toolchain may also enable an individual member. Both paths
    # must reach the same configured feature for rules_cc to deduplicate it.
    cc_feature_set(name = name, all_of = prefix + shared_flags, visibility = ["//visibility:public"])

    if _shared_flags:
        group = toolchain_set + "_shared_flags"
        _shared_flags(name = group, all_of = shared_flags)
        shared_flags = [":" + group]

    cc_feature_set(name = toolchain_set, all_of = prefix + shared_flags, visibility = ["//visibility:public"])
