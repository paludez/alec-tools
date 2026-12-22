"""Every tool has one name: checks messages, undo entries and prompts against the macros' buttonText. No Max needed."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAYLOAD = ROOT / "AlecTools"
FIELD_UNDOS = "transformFields.ms"  # its undo entries are the names of the toolbar's fields
HELPER = "common.ms"                # AlecTools_say, the one place that writes to Max's prompt
EXTRA_NAMES = {"Alec Tools"}        # said by the shared caddy, which belongs to no tool
# words in front of a colon that are not a tool's name: a command bar's mode, a shape in the Listener
NOT_NAMES = {"transformBar.ms": {"Scale"}, "lightConverterWrite.ms": {"Cylinder"}}

# group 1: the name given to a message or an undo entry, as a literal
NAMED = [re.compile(p) for p in (
    r'AlecTools_(?:say|report)\(?\s*"([^"]*)"',
    r'\bundo "([^"]*)"',
    r'pymxs\.undo\(True, "([^"]*)"',
    r'UNDO_NAME = "([^"]*)"',
    r'local label = "([^"]*)"',
    r'#\w+: "([^"]* - [^"]*)"',
    r'default: "([^"]* - [^"]*)"',
)]
LITERAL_HEAD = re.compile(r'"([A-Z][A-Za-z ]*): ')


def macro_names():
    names, problems = set(), []
    for path in sorted((PAYLOAD / "macros").glob("*.mcr")):
        text = path.read_text(encoding="utf-8-sig")
        buttons = re.findall(r'buttonText:"([^"]*)"', text)
        tips = re.findall(r'toolTip:"([^"]*)"', text)
        if buttons != tips:
            problems.append("{}: toolTip differs from buttonText".format(path.name))
        names.update(buttons)
    return names, problems


def bare_names(names):
    """The forms a name must not take in front of a message: without its group, or without the dash."""
    bare = {"Measure", "Create", "Material", "Converter", "Map Converter", "Match Material", "Smart Hide",
            "Get Materials", "Select Same Material", "Material Create", "Move to Layer"}
    for name in names:
        group, short = name.split(" - ", 1)
        bare.update((short, group + " " + short))
    return bare


def is_name(text, names):
    head = text.split(": ")[0]
    return head in names or text == "Create - "  # followed by the shape's name


def main():
    names, problems = macro_names()
    bare = bare_names(names)
    files = [p for p in PAYLOAD.rglob("*") if p.suffix in (".ms", ".py")]
    for path in sorted(files):
        for number, line in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
            where = "{}:{}".format(path.relative_to(ROOT).as_posix(), number)
            if "displayTempPrompt" in line and path.name != HELPER:
                problems.append(where + ": displayTempPrompt outside AlecTools_say")
            if path.name != FIELD_UNDOS:
                for pattern in NAMED:
                    for name in pattern.findall(line):
                        if not is_name(name, names | EXTRA_NAMES):
                            problems.append('{}: "{}" is not a macro name'.format(where, name))
            if path.suffix == ".ms" and not line.lstrip().startswith("--"):
                for head in LITERAL_HEAD.findall(line):
                    if head in bare and head not in EXTRA_NAMES | NOT_NAMES.get(path.name, set()):
                        problems.append('{}: "{}:" is not the full name'.format(where, head))
    for problem in problems:
        print(problem)
    print("{} problem(s)".format(len(problems)))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
