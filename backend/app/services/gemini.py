"""Gemini client wrapper — ported from TheHighers ``backend/app/agents/base.py``.

Wraps the ``google-genai`` SDK (lazy-imported so unit tests run without Google
deps). Supports the Gemini Developer API (api key) by default and Vertex AI
when ``use_vertex`` is set — same client surface either way. Keeps TheHighers'
hard-won safeguards: tenacity retry with exponential backoff, JSON response
mode via ``response_schema``, lenient JSON parsing as last-resort recovery, and
a schema inliner that strips fields Gemini rejects.
"""
from __future__ import annotations

import asyncio
import json
import logging
import re
from functools import lru_cache
from typing import Any

from pydantic import BaseModel
from tenacity import retry, stop_after_attempt, wait_exponential

from app.config import get_settings

log = logging.getLogger(__name__)


class GeminiClient:
    """Thin wrapper over google-genai. One method: single-turn JSON generation."""

    def __init__(self) -> None:
        settings = get_settings()
        from google import genai  # lazy — keeps tests free of the SDK

        if settings.use_vertex:
            self._client = genai.Client(
                vertexai=True,
                project=settings.gcp_project_id,
                location=settings.gcp_region,
            )
        else:
            self._client = genai.Client(api_key=settings.gemini_api_key)

    @retry(
        stop=stop_after_attempt(4),
        wait=wait_exponential(multiplier=1.5, min=2, max=15),
        reraise=True,
    )
    async def generate(
        self,
        *,
        model: str,
        system_instruction: str,
        contents: str,
        response_schema: dict | None = None,
        temperature: float = 0.6,
        max_output_tokens: int = 8192,
    ) -> dict:
        """Returns ``{"text": str, "usage": dict}``."""
        from google.genai import types  # lazy

        config_kwargs: dict[str, Any] = {
            "system_instruction": system_instruction,
            "temperature": temperature,
            "max_output_tokens": max_output_tokens,
        }
        if response_schema is not None:
            config_kwargs["response_mime_type"] = "application/json"
            config_kwargs["response_schema"] = response_schema
        config = types.GenerateContentConfig(**config_kwargs)

        def _call():
            return self._client.models.generate_content(
                model=model, contents=contents, config=config
            )

        resp = await asyncio.to_thread(_call)

        text = ""
        try:
            for cand in resp.candidates or []:
                content = cand.content
                if not content:
                    continue
                for part in content.parts or []:
                    if getattr(part, "text", None):
                        text += part.text
        except Exception as exc:  # noqa: BLE001
            log.warning("response parse fallback: %s", exc)
            text = getattr(resp, "text", "") or ""

        usage: dict[str, int] = {}
        um = getattr(resp, "usage_metadata", None)
        if um is not None:
            usage = {
                "input_tokens": getattr(um, "prompt_token_count", 0) or 0,
                "output_tokens": getattr(um, "candidates_token_count", 0) or 0,
                "total_tokens": getattr(um, "total_token_count", 0) or 0,
            }
        return {"text": text, "usage": usage}


@lru_cache
def get_client() -> GeminiClient:
    return GeminiClient()


_JSON_FENCE = re.compile(r"^```(?:json)?\s*|\s*```$", re.MULTILINE)


def parse_json_lenient(text: str) -> Any:
    """Parse JSON tolerating ```json fences and trailing junk."""
    if not text:
        raise ValueError("empty response")
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        pass

    cleaned = _JSON_FENCE.sub("", text).strip()
    try:
        return json.loads(cleaned)
    except json.JSONDecodeError:
        pass

    for opener, closer in (("{", "}"), ("[", "]")):
        start = cleaned.find(opener)
        if start == -1:
            continue
        depth = 0
        for i in range(start, len(cleaned)):
            ch = cleaned[i]
            if ch == opener:
                depth += 1
            elif ch == closer:
                depth -= 1
                if depth == 0:
                    candidate = cleaned[start : i + 1]
                    try:
                        return json.loads(candidate)
                    except json.JSONDecodeError:
                        break
    raise ValueError(f"could not parse JSON from response: {text[:300]!r}")


def pydantic_to_schema(model: type[BaseModel]) -> dict:
    """JSON schema usable as Gemini response_schema (inlines $refs, strips
    fields Gemini rejects: title/default/additionalProperties/...).

    Keys directly under a ``properties`` dict are property NAMES, not schema
    metadata — they must never be filtered (a field legitimately named
    ``title``, like Activity.title, would otherwise vanish from properties
    while remaining in ``required``, which Vertex rejects with 400).
    """
    raw = model.model_json_schema()
    strip = {"title", "default", "additionalProperties", "$defs", "$schema", "examples"}

    def _resolve(node: Any, defs: dict, in_properties: bool = False) -> Any:
        if isinstance(node, dict):
            if "$ref" in node:
                ref = node["$ref"].split("/")[-1]
                return _resolve(defs.get(ref, {}), defs)
            out = {}
            for k, v in node.items():
                if not in_properties and k in strip:
                    continue
                out[k] = _resolve(v, defs, in_properties=(k == "properties"))
            return out
        if isinstance(node, list):
            return [_resolve(x, defs) for x in node]
        return node

    defs = raw.get("$defs", {})
    return _resolve({k: v for k, v in raw.items() if k != "$defs"}, defs)
