"""ntckit.py — NTC shared test helpers (Python, layered on pytest).

Usage in tests/conftest.py:
    import sys, os
    sys.path.insert(0, os.path.join(os.getenv("NTCKIT_DIR", "tests/_ntckit"), "lib"))
    from ntckit import *            # noqa

Rule: numeric output uses assert_near (tolerance), never exact float equality.
Golden compares go through assert_golden with an explicit UPDATE_GOLDEN=1 path.
VENDORED / EO-owned (scripts/sync-testkit.sh) — edit in ntc-ecosystem-context.
"""
from __future__ import annotations
import os
import pathlib

NTCKIT_VERSION = "0.1.0"


def assert_near(a: float, b: float, eps: float = 1e-9, msg: str = "") -> None:
    assert abs(float(a) - float(b)) <= eps, f"assert_near: |{a}-{b}| > {eps} {msg}"


def assert_cols(path: str, n: int, sep: str = "\t") -> None:
    for i, line in enumerate(_rows(path), 1):
        cols = line.split(sep)
        assert len(cols) == n, f"{path}:{i}: {len(cols)} cols (want {n})"


def assert_bedgraph_valid(path: str) -> None:
    for i, line in enumerate(_rows(path), 1):
        if line[:1] in ("#",) or line.startswith(("track", "browser")):
            continue
        c = line.split("\t")
        assert len(c) == 4, f"{path}:{i}: {len(c)} cols (want 4)"
        assert c[1].isdigit() and c[2].isdigit(), f"{path}:{i}: non-int coords"
        assert int(c[1]) < int(c[2]), f"{path}:{i}: start>=end"


def assert_formakeheatmap_valid(path: str) -> None:
    for i, line in enumerate(_rows(path), 1):
        if line.startswith("#"):
            continue
        c = line.split("\t")
        assert len(c) >= 6, f"{path}:{i}: {len(c)} cols (want >=6)"
        assert c[3].isdigit() and c[4].isdigit(), f"{path}:{i}: non-int start/end"
        assert int(c[3]) <= int(c[4]), f"{path}:{i}: start>end"
        assert c[5] in ("+", "-"), f"{path}:{i}: strand not +/-"


def assert_golden(actual: str, golden: str) -> None:
    ap, gp = pathlib.Path(actual), pathlib.Path(golden)
    if os.getenv("UPDATE_GOLDEN") == "1":
        gp.parent.mkdir(parents=True, exist_ok=True)
        gp.write_bytes(ap.read_bytes())
        print(f"NTCKIT: updated golden {gp}")
        return
    assert gp.exists(), f"no golden {gp} (run with UPDATE_GOLDEN=1 to create)"
    a, g = ap.read_text().splitlines(), gp.read_text().splitlines()
    assert a == g, f"golden mismatch {gp}: first diff at " + _first_diff(a, g)


def _rows(path: str):
    with open(path) as fh:
        for line in fh:
            line = line.rstrip("\n")
            if line:
                yield line


def _first_diff(a, g) -> str:
    for i, (x, y) in enumerate(zip(a, g), 1):
        if x != y:
            return f"line {i}: {x!r} != {y!r}"
    return f"length {len(a)} vs {len(g)}"
