#!/usr/bin/env python3
"""PHP version constraints (composer's require.php): ^ ~ >= <= > < != = , || - ranges and 8.* wildcards.

  phpreq.py check "<constraint>" <php version>   exit 0 when the version satisfies it
  phpreq.py selftest
"""
import re
import sys


def parse_version(s):
    m = re.match(r"^\s*v?(\d+)(?:\.(\d+|[x*]))?(?:\.(\d+|[x*]))?", s)
    if not m:
        raise ValueError("bad version: %r" % s)
    parts = [m.group(1), m.group(2), m.group(3)]
    return [None if p in (None, "x", "*") else int(p) for p in parts]


def pad(v):
    return tuple(0 if p is None else p for p in v)


def bump(v, idx):
    """First version above every version that starts with v[:idx+1]."""
    t = list(pad(v)[: idx + 1]) + [0] * (2 - idx)
    t[idx] += 1
    return tuple(t)


def comparator(op, vs):
    v = parse_version(vs)
    given = sum(1 for p in v if p is not None)  # how many segments were written
    lo = pad(v)
    if op in ("", "=", "=="):
        if given == 3:
            return lambda x: x == lo
        return lambda x: lo <= x < bump(v, max(given, 1) - 1)  # "8.3" or "8.*": the whole series
    if op == "!=":
        if given == 3:
            return lambda x: x != lo
        return lambda x: not (lo <= x < bump(v, max(given, 1) - 1))
    if op == ">=":
        return lambda x: x >= lo
    if op == ">":
        return (lambda x: x >= bump(v, max(given, 1) - 1)) if given < 3 else (lambda x: x > lo)
    if op == "<":
        return lambda x: x < lo
    if op == "<=":
        return (lambda x: x < bump(v, max(given, 1) - 1)) if given < 3 else (lambda x: x <= lo)
    if op == "~":
        up = bump(v, 0) if given <= 2 else bump(v, 1)
        return lambda x: lo <= x < up
    if op == "^":
        if v[0] != 0 or given == 1:
            up = bump(v, 0)
        else:  # ^0.3 is >=0.3 <0.4; ^0.0.3 is >=0.0.3 <0.0.4
            idx = 1
            while idx < 2 and (v[idx] is None or v[idx] == 0) and idx < given - 1:
                idx += 1
            up = bump(v, idx)
        return lambda x: lo <= x < up
    raise ValueError("bad operator: %r" % op)


def and_group(group):
    group = group.strip()
    m = re.match(r"^(\S+)\s+-\s+(\S+)$", group)  # hyphen range
    if m:
        a, b = comparator(">=", m.group(1)), comparator("<=", m.group(2))
        return lambda x: a(x) and b(x)
    group = re.sub(r"(\^|~>?|>=|<=|==|!=|>|<|=)\s+", r"\1", group)  # ">= 8.1" -> ">=8.1"
    checks = []
    for tok in re.split(r"[\s,]+", group):
        if not tok:
            continue
        if tok in ("*", "x", "X"):
            checks.append(lambda x: True)
            continue
        m = re.match(r"^(\^|~>?|>=|<=|==|!=|>|<|=)?(v?\d+(?:\.(?:\d+|[x*]))*)(?:-[0-9A-Za-z.+-]*)?$", tok)
        if not m:
            raise ValueError("cannot read %r" % tok)
        op = (m.group(1) or "").replace("~>", "~")
        checks.append(comparator(op, m.group(2)))
    if not checks:
        raise ValueError("empty constraint")
    return lambda x: all(c(x) for c in checks)


def satisfies(constraint, version):
    x = pad(parse_version(version))
    constraint = re.sub(r"\s*@\w+", "", constraint)  # 8.2@dev
    return any(and_group(g)(x) for g in re.split(r"\s*\|\|?\s*", constraint.strip()) if g.strip())


def selftest():
    cases = [
        ("^8.4.1", "8.4.0", False), ("^8.4.1", "8.4.1", True), ("^8.4.1", "8.5.2", True), ("^8.4.1", "9.0.0", False),
        ("^8.4.1", "8.3.30", False), (">=8.2", "8.3.6", True), (">=8.2", "8.1.99", False),
        ("~8.3.0||^8.4", "8.3.9", True), ("~8.3.0||^8.4", "8.4.2", True), ("~8.3.0||^8.4", "8.2.9", False),
        ("~8.3", "8.9.0", True), ("~8.3", "9.0.0", False), ("~8.3.0", "8.4.0", False),
        (">=8.1 <8.4", "8.3.1", True), (">=8.1 <8.4", "8.4.0", False), (">=8.1,<8.4", "8.2.0", True),
        ("8.2.*", "8.2.7", True), ("8.2.*", "8.3.0", False), ("8.*", "8.4.1", True), ("8.3", "8.3.4", True),
        ("8.3.4", "8.3.5", False), ("8.3.4", "8.3.4", True), (">8.2", "8.2.5", False), (">8.2.1", "8.2.5", True),
        ("<=8.3", "8.3.9", True), ("<8.3", "8.3.0", False), ("!=8.3.1", "8.3.1", False), ("^7.4 || ^8.0", "8.1.0", True),
        ("^9", "8.4.9", False), ("^9", "9.0.1", True), (">=9.0", "8.4.9", False), ("^0.3", "0.3.9", True), ("^0.3", "0.4.0", False),
        ("8.1 - 8.3", "8.3.9", True), ("8.1 - 8.3", "8.4.0", False), (">= 8.2", "8.2.0", True), ("^8.2@dev", "8.3.0", True),
        ("*", "8.0.1", True), (">=8.2.0-rc1", "8.2.0", True), ("^8.4.1", "8.4.2-1+ubuntu", True),
    ]
    bad = 0
    for c, v, want in cases:
        got = satisfies(c, v)
        if got != want:
            bad += 1
            print("FAIL %s vs %s: got %s want %s" % (c, v, got, want))
    print("%d cases, %d failed" % (len(cases), bad))
    return bad


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "selftest":
        sys.exit(1 if selftest() else 0)
    if len(sys.argv) == 4 and sys.argv[1] == "check":
        try:
            sys.exit(0 if satisfies(sys.argv[2], sys.argv[3]) else 1)
        except ValueError as e:
            print(e, file=sys.stderr)
            sys.exit(2)
    sys.exit(2)
