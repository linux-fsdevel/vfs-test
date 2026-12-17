"""Rules that build what the vfs CI images carry, in boxes."""

load("@tine//box:defs.bzl", "box")

def _kernel_impl(ctx: AnalysisContext) -> list[Provider]:
    src = ctx.attrs.src[DefaultInfo].default_outputs[0]
    out = ctx.actions.declare_output("out", dir = True)
    ctx.actions.run(
        cmd_args(
            box.run(box = ctx.attrs.box[box.Info]),
            "bash",
            ctx.attrs.script,
            src,
            ctx.attrs.config,
            out.as_output(),
            " ".join(ctx.attrs.selftests),
        ),
        category = "kernel",
    )
    return [
        DefaultInfo(
            default_output = out,
            sub_targets = {
                name: [DefaultInfo(default_output = out.project(name))]
                for name in ("bzImage", "modules", "selftests")
            },
        ),
    ]

kernel = rule(
    doc = """Build a kernel tree with a given config in a box.

    The output directory holds `bzImage`, `modules/<release>` and, if `selftests` names any
    targets, the installed kselftests in `selftests`. Each is a sub-target as well.
    """,
    impl = _kernel_impl,
    attrs = {
        "box": attrs.dep(providers = [box.Info], doc = "box with the kernel build dependencies"),
        "config": attrs.source(doc = "kernel config, expanded with alldefconfig"),
        "script": attrs.source(doc = "the build script run in the box"),
        "selftests": attrs.list(attrs.string(), default = [], doc = "kselftest targets to build and install"),
        "src": attrs.dep(doc = "the kernel tree, such as a git.checkout()"),
    },
    supports_incoming_transition = True,
)

def _box_build_impl(ctx: AnalysisContext) -> list[Provider]:
    out = ctx.actions.declare_output("out", dir = True)
    ctx.actions.run(
        cmd_args(
            box.run(box = ctx.attrs.box[box.Info]),
            "bash",
            ctx.attrs.script,
            out.as_output(),
            ctx.attrs.args,
        ),
        category = "box_build",
        identifier = ctx.label.name,
    )
    return [
        DefaultInfo(
            default_output = out,
            sub_targets = {
                name: [DefaultInfo(default_output = out.project(name))]
                for name in ctx.attrs.sub_targets
            },
        ),
    ]

box_build = rule(
    doc = """Run a script in a box that fills an output directory.

    The script gets the output directory, then `args`, which name artifacts with
    `$(location ...)`.
    """,
    impl = _box_build_impl,
    attrs = {
        "args": attrs.list(attrs.arg(), default = [], doc = "arguments after the output directory"),
        "box": attrs.dep(providers = [box.Info], doc = "box with the build dependencies"),
        "script": attrs.source(doc = "the script run in the box"),
        "sub_targets": attrs.list(attrs.string(), default = [], doc = "paths of the output exposed as sub-targets"),
    },
    supports_incoming_transition = True,
)

def _tree_impl(ctx: AnalysisContext) -> list[Provider]:
    return [DefaultInfo(default_output = ctx.attrs.src)]

tree = rule(
    doc = "Expose a directory of the package as one artifact.",
    impl = _tree_impl,
    attrs = {
        "src": attrs.source(allow_directory = True),
    },
)
