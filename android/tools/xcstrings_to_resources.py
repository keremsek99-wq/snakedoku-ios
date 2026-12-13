#!/usr/bin/env python3
"""Turn Snakedoku/Localizable.xcstrings (and InfoPlist.xcstrings) into Android string resources.

English keys stay the lookup keys used by L10n. Format tokens are converted:
%lld -> %d, %@ -> %s, including positional forms such as %2$lld.
"""
from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "Snakedoku" / "Localizable.xcstrings"
INFO = ROOT / "Snakedoku" / "InfoPlist.xcstrings"
RES = ROOT / "android" / "app" / "src" / "main" / "res"
LANGS = ["en", "tr", "de", "fr", "es", "ja", "ko"]
FORMAT = re.compile(r"%(\d+\$)?(?:lld|@)")


def resource_name(key: str) -> str:
    digest = hashlib.sha1(key.encode("utf-8")).hexdigest()[:10]
    return "s_" + digest


def to_android_format(text: str) -> str:
    def repl(match: re.Match[str]) -> str:
        pos = match.group(1) or ""
        token = match.group(0)
        kind = "d" if token.endswith("lld") else "s"
        return f"%{pos}{kind}"

    return FORMAT.sub(repl, text)


def escape_bare_percent(text: str) -> str:
    out: list[str] = []
    i = 0
    spec = re.compile(r"%(\d+\$)?[dsf]")
    while i < len(text):
        if text[i] != "%":
            out.append(text[i])
            i += 1
            continue
        matched = spec.match(text, i)
        if matched:
            out.append(matched.group(0))
            i = matched.end()
            continue
        if text.startswith("%%", i):
            out.append("%%")
            i += 2
            continue
        out.append("%%")
        i += 1
    return "".join(out)


def xml_escape(text: str) -> str:
    text = to_android_format(text)
    text = escape_bare_percent(text)
    text = text.replace("\\", "\\\\").replace("\n", "\\n").replace("\r", "")
    text = text.replace("&", "&amp;").replace("<", "&lt;")
    text = text.replace("'", "\\'").replace('"', '\\"')
    return text


def load_strings() -> dict[str, dict[str, str]]:
    catalog = json.loads(CATALOG.read_text())
    info = json.loads(INFO.read_text())
    merged = dict(catalog["strings"])
    merged.update(info["strings"])
    out: dict[str, dict[str, str]] = {}
    for key, entry in merged.items():
        locs = entry.get("localizations") or {}
        values: dict[str, str] = {}
        for lang in LANGS:
            unit = (locs.get(lang) or {}).get("stringUnit") or {}
            value = unit.get("value")
            if value is None:
                en = (locs.get("en") or {}).get("stringUnit") or {}
                value = en.get("value", key)
            values[lang] = value
        out[key] = values
    return out


def write_xml(lang: str, strings: dict[str, dict[str, str]], names: dict[str, str]) -> None:
    folder = RES / ("values" if lang == "en" else f"values-{lang}")
    folder.mkdir(parents=True, exist_ok=True)
    lines = [
        '<?xml version="1.0" encoding="utf-8"?>',
        "<!-- Generated from Snakedoku/Localizable.xcstrings. Do not edit by hand. -->",
        "<resources>",
    ]
    for key in strings:
        value = xml_escape(strings[key][lang])
        formatted = "false" if "%" not in value else "true"
        # A literal %% is not a format argument.
        if formatted == "true" and not re.search(r"%(\d+\$)?[dsf]", value.replace("%%", "")):
            formatted = "false"
        lines.append(
            f'    <string name="{names[key]}" formatted="{formatted}">{value}</string>'
        )
    lines.append("</resources>")
    lines.append("")
    (folder / "strings.xml").write_text("\n".join(lines), encoding="utf-8")


def write_index(strings: dict[str, dict[str, str]], names: dict[str, str]) -> None:
    dest = (
        ROOT
        / "android"
        / "app"
        / "src"
        / "main"
        / "java"
        / "com"
        / "keremsekerci"
        / "purl"
        / "core"
        / "L10nIndex.kt"
    )
    lines = [
        "package com.keremsekerci.purl.core",
        "",
        "import com.keremsekerci.purl.R",
        "",
        "/** English catalog key -> Android string resource. Generated. */",
        "internal object L10nIndex {",
        "    val ids: Map<String, Int> = mapOf(",
    ]
    items = list(strings)
    for i, key in enumerate(items):
        comma = "," if i < len(items) - 1 else ""
        literal = key.replace("\\", "\\\\").replace("$", "\\$").replace('"', '\\"')
        lines.append(f'        "{literal}" to R.string.{names[key]}{comma}')
    lines += ["    )", "}", ""]
    dest.write_text("\n".join(lines), encoding="utf-8")


def main() -> None:
    strings = load_strings()
    names = {key: resource_name(key) for key in strings}
    if len(set(names.values())) != len(names):
        raise SystemExit("resource name collision")
    for lang in LANGS:
        write_xml(lang, strings, names)
    write_index(strings, names)
    print(f"wrote {len(strings)} strings x {len(LANGS)} languages")


if __name__ == "__main__":
    main()
