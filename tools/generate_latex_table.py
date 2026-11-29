"""Build latex.json from the upstream files pinned in the README."""

import argparse
import ast
from collections import defaultdict
import json
from pathlib import Path
import re
from unicodedata import decomposition, digit, normalize


MATH_SYMBOL = re.compile(
    r'^\\UnicodeMathSymbol\{"([0-9A-F]+)\}\{\\(\S+)\s*\}\{\\(\w+)\}'
)
STYLES = {
    "Bbb": "bb",
    "mbf": "bf",
    "mbfit": "bfit",
    "mbfitsans": "sfbfit",
    "mbffrak": "bffrak",
    "mbfsans": "sfbf",
    "mbfscr": "bfscr",
    "mfrak": "frak",
    "mit": "it",
    "mitsans": "sfit",
    "msans": "sf",
    "mscr": "scr",
    "mtt": "tt",
}
NAMED_OPERATORS = (
    "arccos arcsin arctan arg cos cosh cot coth csc deg det dim exp gcd hom inf "
    "ker lg lim ln log max min Pr sec sin sinh sup tan tanh"
).split()


def generate(unicode_math, unicodeit, lean):
    assignments = {
        node.targets[0].id: ast.literal_eval(node.value)
        for node in ast.parse(unicodeit).body
        if isinstance(node, ast.Assign)
    }
    replacements = dict(assignments["REPLACEMENTS"])
    accents = dict(assignments["COMBININGMARKS"])
    scripts = dict(assignments["SUBSUPERSCRIPTS"])
    scripts.update({key: value for key, value in lean.items()
                    if len(key) == 2 and key[0] in "_^"})

    symbols = {}
    for line in unicode_math.splitlines():
        if not line.startswith(r"\UnicodeMathSymbol"):
            continue
        codepoint, name, kind = MATH_SYMBOL.match(line).groups()
        glyph = chr(int(codepoint, 16))
        symbols[name] = glyph
        replacements["\\" + name] = glyph
        if "accent" in kind:
            accents["\\" + name] = glyph

    for name, glyph in symbols.items():
        if name.startswith("mup"):
            replacements["\\" + name[3:]] = glyph
    replacements.update({
        r"\coloneqq": "≔", r"\eqqcolon": "≕",
        r"\llbracket": "⟦", r"\rrbracket": "⟧",
        r"\liminf": "lim inf", r"\limsup": "lim sup", r"\bmod": "mod",
    })
    replacements.update({"\\" + name: name for name in NAMED_OPERATORS})

    alphabets = defaultdict(dict)
    styles = sorted(STYLES, key=len, reverse=True)
    for name, glyph in symbols.items():
        for prefix in styles:
            if not name.startswith(prefix):
                continue
            suffix = name[len(prefix):]
            if glyph.isdecimal():
                letter = str(digit(glyph))
            else:
                letter = suffix if len(suffix) == 1 else replacements.get("\\" + suffix, "")
            if len(letter) == 1:
                alphabets[STYLES[prefix]][letter] = glyph
            break
    alphabets["frak"].update({"I": "ℑ", "R": "ℜ"})
    alphabets["it"]["h"] = "ℎ"
    alphabets["cal"] = alphabets["scr"]

    negations = {}
    for glyph in sorted(set(replacements.values())):
        parts = normalize("NFD", glyph)
        if len(parts) == 2 and parts.endswith("\u0338"):
            negations[parts[0]] = glyph

    fractions = {}
    for start, end in [(0x00BC, 0x00BE), (0x2150, 0x215E), (0x2189, 0x2189)]:
        for cp in range(start, end + 1):
            glyph = chr(cp)
            _, *parts = decomposition(glyph).split()
            ratio = "".join(chr(int(part, 16)) for part in parts).replace("⁄", "/")
            fractions[ratio] = glyph

    return {
        "_source": "Derived from unicode-math, UnicodeIt, and Lean. See README.md for changes and licenses.",
        "accents": accents,
        "alphabets": alphabets,
        "fractions": fractions,
        "negations": negations,
        "replacements": replacements,
        "scripts": scripts,
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("unicode_math_table", type=Path)
    parser.add_argument("unicodeit_data", type=Path)
    args = parser.parse_args()
    project = Path(__file__).resolve().parent.parent
    data = generate(
        args.unicode_math_table.read_text(encoding="utf-8"),
        args.unicodeit_data.read_text(encoding="utf-8"),
        json.loads((project / "abbreviations.json").read_text(encoding="utf-8")),
    )
    (project / "latex.json").write_text(
        json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
    )
