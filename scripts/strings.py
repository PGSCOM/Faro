"""Keep the English base strings file in sync with the Swift sources.

SwiftUI localizes a string literal passed straight to a view (`Text("…")`,
`Button("…")`, `.navigationTitle("…")`…); everything else has to go through
`String(localized: "…")`. This scans the sources for both, turns each
`\\(…)` interpolation into `%@`, and writes them as the English base file
Weblate translates from:

    python3 scripts/strings.py            regenerate Faro/Localization/en.lproj/Localizable.strings
    python3 scripts/strings.py --check    fail if it's stale, or a translation is broken

Convention this depends on: interpolate only `String`s into localized text
(`\\(count.formatted())`, not `\\(count)`). SwiftUI builds the lookup key
from the interpolated types (`String` -> `%@`, `Int` -> `%lld`), so an `Int`
would look up a key this script never wrote and silently show English.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = ROOT / "Faro"
LOCALIZATION = SOURCES / "Localization"
BASE = LOCALIZATION / "en.lproj" / "Localizable.strings"

# A call whose first string literal SwiftUI (or our own helpers, which take a
# LocalizedStringKey) looks up as a localization key.
CALL = re.compile(
    r"(?<![\w.])(?:Text|Button|Label|Section|Toggle|TextField|SecureField|Link|Stepper|Picker|Menu"
    r"|LabeledContent|ContentUnavailableView"
    r"|String\(localized:|LocalizedStringResource|IntentDescription|Summary|@Parameter)\(\s*(?:title:\s*)?\"$"
    r"|LocalizedStringResource \{\s*\"$"
    r"|\.(?:navigationTitle|alert|confirmationDialog|accessibilityLabel|accessibilityHint|help)\(\s*\"$"
    r"|String\(localized:\s*\"$"
)


def literals(source):
    """Yield (key, line) for each localizable literal in one Swift file."""
    i = 0
    while (i := source.find('"', i)) != -1:
        if source.startswith('"""', i):
            i = source.find('"""', i + 3) + 3
            continue
        start = i
        i += 1
        key, depth = [], 0
        while i < len(source):
            c = source[i]
            if depth == 0 and c == "\\" and source[i + 1] == "(":
                # App Intents summaries name their parameter: `\(\.$prompt)` -> `${prompt}`.
                param = re.match(r"\\\(\\\.\$(\w+)\)", source[i:])
                if param:
                    key.append("${" + param.group(1) + "}")
                    i += param.end()
                    continue
                depth, i = 1, i + 2
                key.append("%@")
                continue
            if depth:
                if c == "(":
                    depth += 1
                elif c == ")":
                    depth -= 1
                elif c == '"':  # a nested literal inside the interpolation
                    i = source.find('"', i + 1)
                i += 1
                continue
            if c == "\\":
                key.append(source[i : i + 2])
                i += 2
                continue
            if c == '"':
                break
            key.append(c)
            i += 1
        i += 1
        prefix = source[max(0, start - 80) : start + 1]
        # Keys with no words ("%@ · %@") have nothing to translate.
        if CALL.search(prefix) and re.search(r"[A-Za-z]", re.sub(r"%@|\$\{\w+\}", "", "".join(key))):
            yield "".join(key), source.count("\n", 0, start) + 1


def collect():
    keys = {}
    for path in sorted(SOURCES.rglob("*.swift")):
        for key, line in literals(path.read_text()):
            keys.setdefault(key, str(path.relative_to(ROOT)))
    return keys


def escape(s):
    return s.replace("\n", "\\n")


def render(keys):
    out = []
    for key, where in sorted(keys.items(), key=lambda kv: kv[0].lower()):
        out.append(f"/* {where} */\n\"{escape(key)}\" = \"{escape(key)}\";\n")
    return "\n".join(out)


ENTRY = re.compile(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";', re.M)
PLACEHOLDER = re.compile(r"%(?:\d+\$)?(?:@|lld|ld|d|lf|f)|\$\{\w+\}")


def parse(path):
    return dict(ENTRY.findall(path.read_text(encoding="utf-8")))


def main():
    rendered = render(collect())
    if "--check" not in sys.argv:
        BASE.parent.mkdir(parents=True, exist_ok=True)
        BASE.write_text(rendered, encoding="utf-8")
        print(f"wrote {len(collect())} keys to {BASE.relative_to(ROOT)}")
        return

    errors = []
    if BASE.read_text(encoding="utf-8") != rendered:
        errors.append(f"{BASE.relative_to(ROOT)} is stale: run python3 scripts/strings.py")
    base = parse(BASE)
    for path in sorted(LOCALIZATION.glob("*.lproj/*.strings")):
        if path.parent.name == "en.lproj":
            continue
        source = parse(path.parent.parent / "en.lproj" / path.name)
        for key, value in parse(path).items():
            where = f"{path.relative_to(ROOT)}: \"{key}\""
            if key not in source:
                errors.append(f"{where} no longer exists in English")
            elif sorted(PLACEHOLDER.findall(key)) != sorted(PLACEHOLDER.findall(value)):
                errors.append(f"{where} has different placeholders than English")
    for error in errors:
        print(f"::error::{error}")
    if errors:
        sys.exit(1)
    print(f"ok: {len(base)} keys")


if __name__ == "__main__":
    main()
