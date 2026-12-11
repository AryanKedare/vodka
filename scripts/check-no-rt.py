#!/usr/bin/env python3
"""Check no-DXR preprocessor coverage; this does not compile HLSL or run a GPU.

Requires Python 3 and clang. To also verify the RTX preprocessor tokens against
the source revision this port was based on:

    python scripts/check-no-rt.py --baseline-ref 8c65543e1b02bdb7c3c84e28a6f285f5685c7121

The baseline commit must be available locally (a shallow CI checkout may need
to fetch it). No game files, DXC installation or network access are required.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline-ref", help="optional local Git ref for RTX token comparison")
    parser.add_argument("--clang", default="clang", help="clang executable used only as a preprocessor")
    args = parser.parse_args()
    compiler = shutil.which(args.clang)
    if compiler is None:
        parser.error(f"{args.clang!r} not found; install clang or pass --clang <path>")

    repo = Path(__file__).resolve().parents[1]
    shaders = repo / "shaders" / "replace"
    unguarded = [
        p.name for p in shaders.glob("*.hlsl")
        if re.search(r"\bRayQuery\s*<|\bRaytracingAccelerationStructure\b", p.read_text(encoding="utf-8"))
        and "LARP_NO_RT" not in p.read_text(encoding="utf-8")
    ]
    if unguarded:
        raise RuntimeError(f"ray-query replacements have no LARP_NO_RT guards: {sorted(unguarded)}")
    names = sorted(p.name for p in shaders.glob("*.hlsl") if "LARP_NO_RT" in p.read_text(encoding="utf-8"))
    if not names:
        raise RuntimeError("no LARP_NO_RT shader sources found")

    def git(*arguments):
        return subprocess.check_output(["git", *arguments], cwd=repo)

    def preprocess(path, no_rt=False):
        command = [compiler, "-E", "-P", "-x", "c", "-Wno-invalid-pp-token"]
        if no_rt:
            command.append("-DLARP_NO_RT=1")
        result = subprocess.run(command + [str(path)], capture_output=True, text=True, encoding="utf-8", errors="replace")
        if result.returncode:
            raise RuntimeError(f"preprocessing {path.name} failed:\n{result.stderr}")
        return result.stdout

    def tokens(source):
        return re.findall(r"\w+|[^\s]", source)

    # These registers are the host's RTAS SRVs, triangle-position/instance UAVs
    # and RT counters. Ordinary t252/t254 title-memory resources remain valid.
    rt_register = re.compile(
        r"register\s*\(\s*(?:t(?:248|249|250|251)|u(?:248|249|250|251|252|254))\s*,\s*space1\s*\)"
    )
    dxr_type = re.compile(r"\bRayQuery\s*<|\bRaytracingAccelerationStructure\b")

    with tempfile.TemporaryDirectory(prefix="vodka-shader-check-") as scratch:
        baseline = Path(scratch)
        if args.baseline_ref:
            paths = git("ls-tree", "-r", "--name-only", args.baseline_ref, "--", "shaders/replace").decode().splitlines()
            wanted = {f"shaders/replace/{name}" for name in names}
            for path in paths:
                if path in wanted or path.endswith(".hlsli"):
                    (baseline / Path(path).name).write_bytes(git("show", f"{args.baseline_ref}:{path}"))

        def check(name):
            rtx = preprocess(shaders / name)
            gtx = preprocess(shaders / name, no_rt=True)
            if dxr_type.search(gtx) or rt_register.search(gtx):
                raise RuntimeError(f"{name}: no-RT branch still declares DXR types or host RT buffers")
            if args.baseline_ref:
                if not (baseline / name).is_file():
                    raise RuntimeError(f"{name}: absent from baseline {args.baseline_ref}")
                if tokens(preprocess(baseline / name)) != tokens(rtx):
                    raise RuntimeError(f"{name}: RTX preprocessor tokens differ from {args.baseline_ref}")

        with ThreadPoolExecutor(max_workers=4) as workers:
            list(workers.map(check, names))

    methods = set()
    for name in names:
        methods.update(re.findall(r"\.((?:Committed|Candidate)\w+)\(", (shaders / name).read_text(encoding="utf-8")))
    stub = (shaders / "no_rt_stub.hlsli").read_text(encoding="utf-8")
    missing = sorted(m for m in methods if not re.search(r"\b" + re.escape(m) + r"\(", stub))
    if missing:
        raise RuntimeError(f"no_rt_stub.hlsli lacks query methods: {missing}")
    print(json.dumps({
        "checked_shaders": len(names),
        "gtx_has_no_active_dxr_types_or_rt_root_buffers": True,
        "stub_query_methods_complete": True,
        "rtx_matches_baseline": True if args.baseline_ref else "not requested",
        "validation": "preprocessing only; DXC compilation and Windows GPU tests are still required",
    }, indent=2))


if __name__ == "__main__":
    main()
