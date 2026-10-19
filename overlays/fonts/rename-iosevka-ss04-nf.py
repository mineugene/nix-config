#!/usr/bin/env python3
"""Rename Nerd Font patched Iosevka faces to the shipped ss04 NF names.

The patcher appends "Nerd Font Propo" and keeps the width token in the style,
which makes family names long and dependent on patcher defaults. Oblique faces
duplicate the italic ones for terminal use and are dropped.
"""

import sys

from fontTools.ttLib import TTCollection

FAMILIES = {
    "IosevkaFixed Nerd Font Propo": "IosevkaFixed NF",
    "IosevkaTerm Nerd Font Propo": "IosevkaTerm NF",
    "Iosevka Nerd Font Propo": "Iosevka NF",
}


def names_of(font):
    name = font["name"]
    family = name.getDebugName(16) or name.getDebugName(1)
    style = name.getDebugName(17) or name.getDebugName(2) or "Regular"
    return family, style


def rename(font):
    name = font["name"]
    old_family, old_style = names_of(font)
    if old_family not in FAMILIES:
        raise SystemExit(f"unexpected family: {old_family!r}")
    old_unique = name.getDebugName(3) or ""

    tokens = old_style.split()
    extended = "Extended" in tokens
    style = " ".join(t for t in tokens if t != "Extended") or "Regular"
    family = FAMILIES[old_family] + (" Ext" if extended else "")
    full = family + ("" if style == "Regular" else " " + style)
    postscript = family.replace(" ", "")
    if style != "Regular":
        postscript += "-" + style.replace(" ", "")
    version = old_unique[len(old_family) + len(old_style) :].strip()

    values = {
        1: family,
        2: style,
        3: f"{family} {version}".strip(),
        4: full,
        6: postscript,
        16: family,
        17: style,
    }
    records = [(r.nameID, r.platformID, r.platEncID, r.langID) for r in name.names]
    for name_id, platform_id, encoding_id, language_id in records:
        if name_id in values:
            name.setName(
                values[name_id], name_id, platform_id, encoding_id, language_id
            )
        elif name_id in (18, 19, 20, 21, 22):
            current = name.getName(name_id, platform_id, encoding_id, language_id)
            if current is None:
                continue
            text = current.toUnicode().replace(old_family, family)
            name.setName(text, name_id, platform_id, encoding_id, language_id)


def main():
    if len(sys.argv) < 2:
        raise SystemExit(f"usage: {sys.argv[0]} FONT.ttc...")
    for path in sys.argv[1:]:
        collection = TTCollection(path)
        collection.fonts = [
            font for font in collection.fonts if "Oblique" not in names_of(font)[1]
        ]
        for font in collection.fonts:
            rename(font)
        collection.save(path)


if __name__ == "__main__":
    main()
