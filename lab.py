"""Compile a synthetic acceptance example to one portable read-only query."""

import argparse
import json
import re
import sqlite3
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent
COLUMNS = {
    "leads": "tenant,lead_id,contact_ok",
    "events": "tenant,event_id,lead_id,kind,event_day",
    "expected": "tenant,position_no,lead_id,score,badge,replies,demos",
}


def load(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8"))


def integer(n, minimum=0):
    if type(n) is not int or not minimum <= n <= 100000:
        raise ValueError("Expected bounded nonnegative integer")
    return n


def literal(value):
    # Only identifiers and ISO dates from the synthetic example become literals.
    if isinstance(value, str) and re.fullmatch(r"[A-Za-z0-9_-]{1,48}", value):
        return "'" + value + "'"
    return str(integer(value))


def day(text):
    result = date.fromisoformat(text)
    if result.isoformat() != text:
        raise ValueError("Use YYYY-MM-DD")
    return result


def source(name, rows):
    fields = COLUMNS[name].split(",")
    if not rows or len(rows) > 200:
        raise ValueError("Use 1–200 synthetic rows per input")
    parts = []
    for row in rows:
        if len(row) != len(fields):
            raise ValueError("Unexpected row width")
        for key, value in zip(fields, row):
            if key in ("contact_ok", "position_no", "score", "replies", "demos"):
                integer(value)
            elif not isinstance(value, str):
                raise ValueError("Expected a synthetic text value")
        parts.append("SELECT " + ", ".join(map(literal, row)))
    return (
        ("deliveries" if name == "events" else name)
        + " ("
        + ", ".join(fields)
        + ") AS (\n    "
        + "\n    UNION ALL ".join(parts)
        + "\n)"
    )


def compile_sql(spec, case, naive=False):
    inputs = [source(k, case[k]) for k in COLUMNS]
    keys = set()
    for org, lead, consent in case["leads"]:
        if (org, lead) in keys or consent not in (0, 1):
            raise ValueError("Duplicate lead or invalid contact status")
        keys.add((org, lead))
    for org, _, lead, kind, when in case["events"]:
        if (org, lead) not in keys or kind not in ("reply", "demo"):
            raise ValueError("Unrecognized lead or event type")
        day(when)
    end = day(spec["as_of"])
    start = end - timedelta(days=integer(spec["window_days"], 1) - 1)
    if set(spec["points"]) != {"reply", "demo"}:
        raise ValueError("Unexpected scoring policy")
    queue = (
        (ROOT / "sql/queue.sql")
        .read_text()
        .strip()
        .format(
            start_day=literal(start.isoformat()),
            end_day=literal(end.isoformat()),
            reply=integer(spec["points"]["reply"]),
            demo=integer(spec["points"]["demo"]),
            hot=integer(spec["hot_at"], 1),
        )
    )
    if naive:
        queue = queue.replace("LEFT JOIN unique_events e", "LEFT JOIN deliveries e")
    return (
        "WITH "
        + ",\n".join(inputs + [queue, (ROOT / "sql/check.sql").read_text().strip()])
        + ";\n"
    )


def run(sql):
    db = sqlite3.connect(":memory:")
    try:
        db.execute("PRAGMA query_only = ON")
        return db.execute(sql).fetchall()
    finally:
        db.close()


def main():
    p = argparse.ArgumentParser()
    p.add_argument(
        "--naive",
        action="store_true",
        help="Count repeated deliveries to demonstrate the bug",
    )
    p.add_argument(
        "--sql", action="store_true", help="Print the standalone Snowsight worksheet"
    )
    args = p.parse_args()
    case = load("examples/relay.json")
    query = compile_sql(load("spec.json"), case, args.naive)
    if args.sql:
        print(query, end="")
        return 0
    rows = run(query)
    print("result | tenant | rank | lead | points | badge | replies | demos")
    for row in rows:
        print(" | ".join(map(str, row)))
    return (
        0
        if len(rows) == len(case["expected"]) and all(r[0] == "PASS" for r in rows)
        else 1
    )


if __name__ == "__main__":
    raise SystemExit(main())
