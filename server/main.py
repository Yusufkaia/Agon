"""Firebase Cloud Functions (Python) for Agon.

analyze_video — callable, App Check enforced. The app uploads the clip to
gs://<bucket>/uploads/<uid>/<file>, then calls this with the on-device measurements.
Gemini runs on Vertex AI with the project's own service account (no API key in the app
or in the code). Setup: docs/firebase-setup.md.
"""
from __future__ import annotations

import json
import time

from firebase_admin import firestore, initialize_app, storage
from firebase_functions import https_fn, options
from firebase_functions.params import PROJECT_ID, StringParam
from google import genai
from google.genai import types

from agon_analysis import quota, service

initialize_app()

# Deploy-time parameters (firebase deploy asks for them once; stored in server/.env.<project>).
GEMINI_MODEL = StringParam("GEMINI_MODEL", default="gemini-2.5-flash",
                           description="Gemini model for free-tier analyses (check the current model list)")
GEMINI_MODEL_PRO = StringParam("GEMINI_MODEL_PRO", default="gemini-2.5-pro",
                               description="Gemini model for Agon Pro analyses")
GEMINI_LOCATION = StringParam("GEMINI_LOCATION", default="global", description="Vertex AI location")
GEMINI_VIDEO_FPS = StringParam("GEMINI_VIDEO_FPS", default="5",
                               description="Frames per second the model samples (fast moves need > 1; empty = model default)")
DEV_UNLOCK_ALL = StringParam("DEV_UNLOCK_ALL", default="true",
                             description="true = everyone is Pro (mirrors Entitlements.devUnlockAll); false in Faz 4")
REGION = "europe-west1"

_client: genai.Client | None = None


def _gemini() -> genai.Client:
    global _client
    if _client is None:
        _client = genai.Client(vertexai=True, project=PROJECT_ID.value, location=GEMINI_LOCATION.value)
    return _client


def _log_usage(model: str, resp, seconds: float) -> None:
    """One structured log line per Gemini call (Cloud Logging → cost per analysis, A5/A6)."""
    u = getattr(resp, "usage_metadata", None)
    print(json.dumps({
        "severity": "INFO",
        "message": "gemini_usage",
        "model": model,
        "seconds": round(seconds, 1),
        "prompt_tokens": getattr(u, "prompt_token_count", None),
        "output_tokens": getattr(u, "candidates_token_count", None),
        "thinking_tokens": getattr(u, "thoughts_token_count", None),
        "total_tokens": getattr(u, "total_token_count", None),
    }), flush=True)


def _generate_with(model: str):
    def generate(system: str, user: str, schema: dict, uri: str, mime: str) -> str:
        fps = GEMINI_VIDEO_FPS.value.strip()
        video = types.Part(
            file_data=types.FileData(file_uri=uri, mime_type=mime),
            video_metadata=types.VideoMetadata(fps=float(fps)) if fps else None,
        )
        started = time.monotonic()
        resp = _gemini().models.generate_content(
            model=model,
            contents=[types.Content(role="user", parts=[video, types.Part(text=user)])],
            config=types.GenerateContentConfig(
                system_instruction=system,
                response_mime_type="application/json",
                response_json_schema=schema,
                temperature=0.2,  # consistency: same clip → similar report (§ 6)
                seed=7,
                max_output_tokens=4096,
            ),
        )
        _log_usage(model, resp, time.monotonic() - started)
        return resp.text or ""

    return generate


class _FirestoreQuota:
    def __init__(self) -> None:
        self.db = firestore.client()

    def _ref(self, uid: str):
        return self.db.collection("usage").document(quota.doc_id(uid))

    def used(self, uid: str) -> int:
        snap = self._ref(uid).get()
        return int((snap.to_dict() or {}).get("count", 0)) if snap.exists else 0

    def consume(self, uid: str, limit: int) -> bool:
        ref = self._ref(uid)

        @firestore.transactional
        def tx(transaction) -> bool:
            snap = ref.get(transaction=transaction)
            count = int((snap.to_dict() or {}).get("count", 0)) if snap.exists else 0
            if count >= limit:
                return False
            transaction.set(ref, {"count": count + 1, "uid": uid, "month": quota.month_key()}, merge=True)
            return True

        return tx(self.db.transaction())


def _is_pro(uid: str) -> bool:
    if DEV_UNLOCK_ALL.value.lower() == "true":
        return True
    # Faz 4: written by the StoreKit / RevenueCat webhook, never by the client.
    snap = firestore.client().collection("users").document(uid).get()
    return bool((snap.to_dict() or {}).get("pro")) if snap.exists else False


@https_fn.on_call(
    region=REGION,
    enforce_app_check=True,
    memory=options.MemoryOption.MB_512,
    timeout_sec=180,
    max_instances=20,
)
def analyze_video(req: https_fn.CallableRequest) -> dict:
    if req.auth is None:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.UNAUTHENTICATED, "sign-in required")
    uid = req.auth.uid
    pro = _is_pro(uid)
    bucket = storage.bucket()
    try:
        return service.run(
            req.data if isinstance(req.data, dict) else {},
            uid,
            bucket=bucket.name,
            is_pro=pro,
            generate=_generate_with(GEMINI_MODEL_PRO.value if pro else GEMINI_MODEL.value),
            quota_store=_FirestoreQuota(),
            delete_video=lambda p: bucket.blob(p).delete(),
        )
    except service.AnalysisError as e:
        code = {
            "invalid": https_fn.FunctionsErrorCode.INVALID_ARGUMENT,
            "quota": https_fn.FunctionsErrorCode.RESOURCE_EXHAUSTED,
            "rejected": https_fn.FunctionsErrorCode.FAILED_PRECONDITION,
        }.get(e.code, https_fn.FunctionsErrorCode.INTERNAL)
        raise https_fn.HttpsError(code, e.message, {"reason": e.reason} if e.reason else None) from None


# ---------------------------------------------------------------- Mystery Athlete (Faz 3)

from datetime import datetime, timezone  # noqa: E402

from agon_guess import service as guess  # noqa: E402

GUESS_MODEL = StringParam("GUESS_MODEL", default="gemini-3.8-flash",
                          description="Gemini model for the Mystery Athlete reporter")


class _FirestoreGuessStore:
    """One document per user: guess/{uid} (closed to clients by firestore.rules)."""

    def __init__(self) -> None:
        self.db = firestore.client()

    def load(self, uid: str) -> dict | None:
        snap = self.db.collection("guess").document(uid).get()
        return snap.to_dict() if snap.exists else None

    def save(self, uid: str, doc: dict) -> None:
        self.db.collection("guess").document(uid).set(doc)


def _reporter_generate(system: str, user: str, schema: dict) -> str:
    model = GUESS_MODEL.value
    started = time.monotonic()
    resp = _gemini().models.generate_content(
        model=model,
        contents=[types.Content(role="user", parts=[types.Part(text=user)])],
        config=types.GenerateContentConfig(
            system_instruction=system,
            response_mime_type="application/json",
            response_json_schema=schema,
            temperature=0.3,
            max_output_tokens=1024,
        ),
    )
    _log_usage(model, resp, time.monotonic() - started)
    return resp.text or ""


_GUESS_CODES = {
    "invalid": https_fn.FunctionsErrorCode.INVALID_ARGUMENT,
    "no_case": https_fn.FunctionsErrorCode.NOT_FOUND,
    "limit": https_fn.FunctionsErrorCode.RESOURCE_EXHAUSTED,
    "rate": https_fn.FunctionsErrorCode.RESOURCE_EXHAUSTED,
    "daily": https_fn.FunctionsErrorCode.RESOURCE_EXHAUSTED,
    "solved": https_fn.FunctionsErrorCode.FAILED_PRECONDITION,
}


def _guess_call(req: https_fn.CallableRequest, fn) -> dict:
    if req.auth is None:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.UNAUTHENTICATED, "sign-in required")
    payload = req.data if isinstance(req.data, dict) else {}
    try:
        return fn(req.auth.uid, payload, datetime.now(timezone.utc))
    except guess.GuessError as e:
        raise https_fn.HttpsError(_GUESS_CODES.get(e.code, https_fn.FunctionsErrorCode.INTERNAL), e.message,
                                  {"reason": e.code}) from None


_GUESS_OPTS = dict(region=REGION, enforce_app_check=True, memory=options.MemoryOption.MB_256,
                   timeout_sec=30, max_instances=20)


@https_fn.on_call(**_GUESS_OPTS)
def guess_case(req: https_fn.CallableRequest) -> dict:
    return _guess_call(req, lambda uid, p, now: guess.open_case(
        uid, p, store=_FirestoreGuessStore(), is_pro=_is_pro(uid), now=now))


@https_fn.on_call(**_GUESS_OPTS)
def guess_ask(req: https_fn.CallableRequest) -> dict:
    return _guess_call(req, lambda uid, p, now: guess.ask(
        uid, p, store=_FirestoreGuessStore(), is_pro=_is_pro(uid), now=now, generate=_reporter_generate))


@https_fn.on_call(**_GUESS_OPTS)
def guess_submit(req: https_fn.CallableRequest) -> dict:
    return _guess_call(req, lambda uid, p, now: guess.submit(uid, p, store=_FirestoreGuessStore(), now=now))


@https_fn.on_call(**_GUESS_OPTS)
def guess_search(req: https_fn.CallableRequest) -> dict:
    return _guess_call(req, lambda uid, p, now: guess.search(p))
