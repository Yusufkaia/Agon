"""Monthly analysis quota (docs/pro-vs-free.md): free 1, Pro 30 — mirrors lib/state/entitlements.dart."""
from __future__ import annotations

from datetime import datetime, timezone

FREE_PER_MONTH = 1
PRO_PER_MONTH = 30


def month_key(now: datetime | None = None) -> str:
    now = now or datetime.now(timezone.utc)
    return f"{now.year}-{now.month:02d}"


def limit(is_pro: bool) -> int:
    return PRO_PER_MONTH if is_pro else FREE_PER_MONTH


def doc_id(uid: str, now: datetime | None = None) -> str:
    """Firestore document in collection `usage` holding {count} for one user and month."""
    return f"{uid}_{month_key(now)}"


def remaining(used: int, is_pro: bool) -> int:
    return max(0, limit(is_pro) - used)
