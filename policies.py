"""A structured policy produces the exact acceptance text the reviewer approves."""


def criteria(s):
    p = s["points"]
    return {
        "AC1": f"A reply earns {p['reply']} points and a demo earns {p['demo']} points. Replayed deliveries add nothing.",
        "AC2": f"Count only the {s['window_days']} UTC dates ending {s['as_of']}, inclusive.",
        "AC3": "Do not rank opted-out leads. Keep eligible leads with no recent activity.",
        "AC4": "Rank within each tenant by score descending, then lead ID ascending.",
        "AC5": "Conflicting payloads for one event ID within a tenant stop the run.",
        "AC6": f"Show HOT at {s['hot_at']} points or above and explain each score.",
    }


def validate(s):
    if set(s) != {"version", "as_of", "window_days", "points", "hot_at", "acceptance"}:
        raise ValueError("Unexpected policy fields")
    if s["acceptance"] != criteria(s):
        raise ValueError(
            "Acceptance text disagrees with policy. Review criteria before proceeding."
        )
