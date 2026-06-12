"""pydantic_to_schema — Vertex-compatible response_schema generation."""
from __future__ import annotations

from app.schemas.itinerary import GeneratedItinerary
from app.services.gemini import pydantic_to_schema


def _walk(node, fn):
    fn(node)
    if isinstance(node, dict):
        for value in node.values():
            _walk(value, fn)
    elif isinstance(node, list):
        for item in node:
            _walk(item, fn)


def test_property_named_title_survives():
    """Regression: Activity.title must stay in properties even though 'title'
    is also a JSON-schema metadata key (Vertex 400s when required lists a
    field absent from properties)."""
    schema = pydantic_to_schema(GeneratedItinerary)

    activity = (
        schema["properties"]["days"]["items"]
        ["properties"]["activities"]["items"]
    )
    assert "title" in activity["properties"]
    assert set(activity["required"]) <= set(activity["properties"])


def test_required_always_subset_of_properties():
    schema = pydantic_to_schema(GeneratedItinerary)

    problems = []

    def check(node):
        if isinstance(node, dict) and "required" in node:
            props = set(node.get("properties", {}))
            missing = set(node["required"]) - props
            if missing:
                problems.append(missing)

    _walk(schema, check)
    assert not problems, f"required fields missing from properties: {problems}"


def test_metadata_keys_are_stripped():
    schema = pydantic_to_schema(GeneratedItinerary)

    def check(node):
        if isinstance(node, dict) and "properties" in node:
            # schema-level metadata must be gone (these are dict-of-schema
            # nodes, so 'title' here would be Pydantic's model title)
            assert "$defs" not in node
            assert "additionalProperties" not in node

    _walk(schema, check)
    assert "$schema" not in schema
    assert "title" not in schema  # model-level title (not a property name)
    assert "$defs" not in schema
