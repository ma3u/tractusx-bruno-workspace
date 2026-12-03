#!/usr/bin/env python3
"""Turn an OpenAPI 3.1 document (as FastAPI writes it, for example the Industry Core Hub backend) into OpenAPI 3.0.3.

Why: Bruno's API Specs panel (Swagger UI inside the app) cannot resolve the $refs of a 3.1 document ("Resolver
error ... Could not resolve reference: Evaluation failed on URI file:///...index.html#/components/schemas/...").
3.0 documents resolve.

What changes: anyOf/oneOf with {"type": "null"} and type: [x, "null"] become nullable: true; a schema's examples list
becomes example; const becomes a one-value enum; exclusiveMinimum/Maximum numbers become the 3.0 boolean form;
contentMediaType for binary becomes format: binary. Everything else stays.

Usage: tools/openapi-31-to-30.py in.json out.json   (JSON out; convert to YAML with any tool if you like)
"""
import json
import sys

SCHEMA_KEYS = {"schema", "items", "additionalProperties", "not"}
SCHEMA_MAPS = {"properties", "schemas", "patternProperties"}
SCHEMA_LISTS = {"anyOf", "oneOf", "allOf", "prefixItems"}


def is_null(s):
    return isinstance(s, dict) and s.get("type") == "null" and len(s) == 1


def schema(s):
    if not isinstance(s, dict):
        return s
    s = {k: v for k, v in s.items()}
    for key in ("anyOf", "oneOf"):
        if key in s and any(is_null(x) for x in s[key]):
            rest = [x for x in s[key] if not is_null(x)]
            s["nullable"] = True
            if len(rest) == 1:
                del s[key]
                only = rest[0]
                if "$ref" in only:      # siblings of $ref are ignored in 3.0: wrap it
                    s["allOf"] = [only]
                else:
                    s = {**only, **s}
            else:
                s[key] = rest
    t = s.get("type")
    if isinstance(t, list):
        types = [x for x in t if x != "null"]
        if len(types) < len(t):
            s["nullable"] = True
        s["type"] = types[0] if len(types) == 1 else types
        if isinstance(s["type"], list):     # several types: 3.0 has no such thing
            del s["type"]
    if isinstance(s.get("examples"), list):
        ex = s.pop("examples")
        if ex:
            s.setdefault("example", ex[0])
    if "const" in s:
        s["enum"] = [s.pop("const")]
    for k in ("exclusiveMinimum", "exclusiveMaximum"):
        if isinstance(s.get(k), (int, float)) and not isinstance(s.get(k), bool):
            s[k.replace("exclusive", "").lower()] = s[k]
            s[k] = True
    if s.get("contentMediaType") == "application/octet-stream" or s.pop("contentEncoding", None) == "binary":
        s.pop("contentMediaType", None)
        s["format"] = "binary"
    s.pop("contentMediaType", None)
    for k, v in list(s.items()):
        if k in SCHEMA_KEYS and isinstance(v, dict):
            s[k] = schema(v)
        elif k in SCHEMA_MAPS and isinstance(v, dict):
            s[k] = {n: schema(x) for n, x in v.items()}
        elif k in SCHEMA_LISTS and isinstance(v, list):
            s[k] = [schema(x) for x in v]
    if "prefixItems" in s:
        s.pop("prefixItems")
    return s


def walk(node):
    """Find the schema objects outside components.schemas: parameters, media types, headers."""
    if isinstance(node, dict):
        out = {}
        for k, v in node.items():
            if k == "schema" and isinstance(v, dict):
                out[k] = schema(v)
            elif k == "schemas" and isinstance(v, dict):
                out[k] = {n: schema(x) for n, x in v.items()}
            else:
                out[k] = walk(v)
        return out
    if isinstance(node, list):
        return [walk(x) for x in node]
    return node


doc = json.load(open(sys.argv[1]))
doc = walk(doc)
doc["openapi"] = "3.0.3"
doc.pop("jsonSchemaDialect", None)
doc.pop("webhooks", None)
json.dump(doc, open(sys.argv[2], "w"), indent=2, ensure_ascii=False)
print(f"{sys.argv[2]}: OpenAPI 3.0.3, {len(doc.get('paths', {}))} paths, "
      f"{len(doc.get('components', {}).get('schemas', {}))} schemas")
