"""Check which configured runtime artifacts reach a consumer on each platform."""

_ConsumerInfo = provider(
    doc = "The runtime inputs and platform color seen by a configured consumer.",
    fields = ["color", "files"],
)

def _consumer_impl(ctx):
    files = {
        "builtins archive": ctx.file.runtime,
        "startup object": ctx.file.startup,
    }
    return [
        DefaultInfo(files = depset(files.values())),
        _ConsumerInfo(files = files, color = ctx.attr.color),
    ]

consumer = rule(
    implementation = _consumer_impl,
    attrs = {
        "color": attr.string(),
        "runtime": attr.label(mandatory = True, allow_single_file = True),
        "startup": attr.label(mandatory = True, allow_single_file = True),
    },
)

_PLATFORMS = "//command_line_option:platforms"
_TOOLS = "//command_line_option:extra_toolchains"
_MODE = "//command_line_option:compilation_mode"
_COPT = "//command_line_option:copt"

def _options(platform, mode = "opt", tools = [], copt = []):
    return {_PLATFORMS: [Label(platform)], _MODE: mode, _TOOLS: tools, _COPT: copt}

def _split_impl(_settings, _attr):
    runtime = "@llvm//platforms:linux_x86_64"
    tools = [str(Label("@llvm_toolchains//:all"))]
    return {
        "base": _options(runtime),
        "red": _options(":red", copt = ["-DCALLER_ONLY"]),
        "blue": _options(":blue"),
        "green": _options(":green"),
        "base_dbg": _options(runtime, mode = "dbg"),
        "red_dbg": _options(":red", mode = "dbg"),
        "base_override": _options(runtime, tools = tools),
        "red_override": _options(":red", tools = tools),
    }

_split = transition(
    implementation = _split_impl,
    inputs = [],
    outputs = [_PLATFORMS, _TOOLS, _MODE, _COPT],
)

def _check_pair(files, left, right, shared):
    for kind, a in files[left].items():
        b = files[right][kind]
        if (a == b) != shared:
            fail("{} and {} should use {} {}: {} and {}".format(
                left,
                right,
                "the same" if shared else "a different",
                kind,
                a.path,
                b.path,
            ))

def _sharing_test_impl(ctx):
    # Windows CI builds analysis tests without running them. Check the files
    # here so a regression also fails that build.
    files = {}
    for case, target in ctx.split_attr.consumer.items():
        info = target[_ConsumerInfo]
        files[case] = info.files
        if case in ["red", "blue", "green"] and info.color != case:
            fail("Expected consumer color %r, got %r" % (case, info.color))

    _check_pair(files, "base", "red", shared = True)
    _check_pair(files, "base", "blue", shared = True)
    _check_pair(files, "base_dbg", "red_dbg", shared = True)
    _check_pair(files, "base", "green", shared = False)
    _check_pair(files, "red", "red_dbg", shared = False)
    _check_pair(files, "base_override", "red_override", shared = False)

    return [AnalysisTestResultInfo(success = True, message = "Runtime sharing checks passed.")]

sharing_test = rule(
    implementation = _sharing_test_impl,
    analysis_test = True,
    test = True,
    attrs = {
        "consumer": attr.label(cfg = _split),
        "_allowlist_function_transition": attr.label(default = "@bazel_tools//tools/allowlists/function_transition_allowlist"),
    },
)
