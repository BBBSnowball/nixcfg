#! /usr/bin/env nix-shell
#! nix-shell -i python3 -p python3

import re
import os
import shlex
import subprocess
import sys
from datetime import datetime
from pathlib import Path

def update_todo_file(todo_file, editor):
    lines = todo_file.read_text(encoding="utf-8").split("\n")

    FLAKE_UPDATE = re.compile(
        r"pick[ \t]+[0-9a-fA-F]+[ \t]+"
        r"(?P<path>(?:.*/)?flake\.lock): Update"
    )

    previous_path = None
    for index, line in enumerate(lines):
        match = FLAKE_UPDATE.fullmatch(line)

        if match is None:
            previous_path = None
            continue

        path = match.group("path")

        if path == previous_path:
            lines[index] = "squash" + line[len("pick"):]

        previous_path = path

    todo_file.write_text("\n".join(lines), encoding="utf-8")

    if editor != "":
        p = subprocess.run([*shlex.split(editor), str(todo_file)])
        return p.returncode
    else:
        return 0

class ParseError(Exception):
    pass

def update_commit_message(file, editor):
    SUBJECT_RE = re.compile(
        r"(?P<path>(?:.*/)?flake\.lock): Update"
    )
    INPUT_RE = re.compile(
        r"• Updated input '(?P<name>[^']+)':"
    )
    STATE = r"'[^']+' \([^()]+\)"
    BEFORE_RE = re.compile(rf"    (?P<state>{STATE})")
    AFTER_RE = re.compile(rf"  → (?P<state>{STATE})")
    HEADER = ["", "Flake lock file updates:", ""]

    index = 0
    lines = []
    output_lines = []

    try:
        lines = file.read_text(encoding="utf-8").splitlines()

        if not lines:
            raise ParseError("Empty commit message")

        subject = SUBJECT_RE.fullmatch(lines[0])
        if subject is None or lines[1:4] != HEADER:
            raise ParseError("unexpected lines")
        output_lines.extend(lines[0:4])
        index += 4

        lock_path = subject.group("path")
        mode = "first"

        updates = {}

        while index < len(lines):
            line = lines[index]

            if line.startswith("#") or line == "":
                output_lines.append(line)
                index += 1
                continue

            subject = SUBJECT_RE.fullmatch(line)
            if subject:
                if subject.group("path") != lock_path:
                    raise ParseError("Different lock files")
                if lines[index + 1:index + 4] != HEADER:
                    raise ParseError("unexpected lines")

                while len(output_lines) > 1 and output_lines[-2] == "" and output_lines[-1] == "":
                    output_lines.pop()

                mode = "update"
                #output_lines.extend(lines[index:index+4])
                index += 4
                continue

            input_match = INPUT_RE.fullmatch(line)
            if input_match and index + 2 < len(lines):
                before = BEFORE_RE.fullmatch(lines[index + 1])
                after = AFTER_RE.fullmatch(lines[index + 2])
                if before is None or after is None:
                    raise ParseError("Invalid before/after state")

                name = input_match.group("name")
                before_state = before.group("state")
                after_state = after.group("state")

                previous = updates.get(name)
                if mode == "first" or previous is None:
                    if mode != "first" and output_lines[-1] == "":
                        output_lines.pop()
                    updates[name] = {
                        "line": len(output_lines),
                        "after": after_state,
                    }
                    output_lines.extend(lines[index:index+3])
                elif previous["after"] != before_state:
                    raise ParseError(f"State mismatch for {name!r}: {previous["after"]!r} != {before_state!r}")
                else:
                    # update previous line
                    output_lines[previous["line"] + 2] = lines[index + 2]
                    updates[name]["after"] = after_state

                index += 3
                continue

            raise ParseError(f"Cannot parse line {index + 1}: {line!r}")

        if mode != "update" or not updates:
            raise ParseError("Expected two nonempty update messages")

        output = "\n".join(output_lines) + "\n"
        file.write_text(output, encoding="utf-8")

    except ParseError as e:
        print("ERROR: " + str(e), file=sys.stderr)

        output_lines.insert(0, "# ERROR: We couldn't parse these messages. Fix this or remove everything to abort.")
        output_lines.insert(1, "")
        output_lines.append(f"# ERROR: {e}:")
        output_lines.extend(lines[index:])
        output = "\n".join(output_lines) + "\n"
        file.write_text(output, encoding="utf-8")

        if editor != "":
            p = subprocess.run([*shlex.split(editor), str(file)])
            return p.returncode
        else:
            return 1

def update_commits_after(commit):
    backup_tag = datetime.now().strftime("backup-%Y-%m-%d--%H-%M-%S")
    subprocess.check_call(["git", "tag", backup_tag])
    print(f"Saved current head in tag {backup_tag}")

    editor = (
        os.environ.get("GIT_EDITOR")
        or os.environ.get("EDITOR")
        or "vi"
    )
    #os.environ["GIT_EDITOR"] = os.environ["EDITOR"] = shlex.join([sys.argv[0], "--editor", editor])
    # avoid going through nix-shell again on each call
    os.environ["GIT_EDITOR"] = os.environ["EDITOR"] = shlex.join([sys.executable, sys.argv[0], "--editor", editor])

    p = subprocess.run(["git", "revise", "-i", commit])
    return p.returncode

def main() -> int:
    if len(sys.argv) == 4 and sys.argv[1] == "--editor":
        editor = sys.argv[2]
        file = Path(sys.argv[3])
        if file.name == "git-revise-todo":
            return update_todo_file(file, editor)
        elif file.name == "COMMIT_EDITMSG":
            return update_commit_message(file, editor)
        else:
            raise Exception(f"unsupported filename with --editor argument: {repr(file)}")
    elif len(sys.argv) == 2:
        return update_commits_after(sys.argv[1])
    else:
        print(f"Usage: {sys.argv[0]} origin/main", file=sys.stderr)
        return 2

if __name__ == "__main__":
    raise SystemExit(main())

