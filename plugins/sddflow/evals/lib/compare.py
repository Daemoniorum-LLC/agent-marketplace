"""compare.py <fixture dir> <workspace> <changed|other>: what differs between the two, read from the files alone; nothing
in the workspace's own git settings is used. "changed": every file or link added, changed or removed, .git and
__pycache__ left out. "other": every file under the evidence directory that is neither a document nor the ledger."""
import os
import sys


def tree(root):
    found = {}
    def fail(error):
        raise error
    for folder, dirs, files in os.walk(root, onerror=fail):
        links = [d for d in dirs if os.path.islink(os.path.join(folder, d))]
        dirs[:] = [d for d in dirs if d not in (".git", "__pycache__") and d not in links]
        for name in files + links:
            path = os.path.join(folder, name)
            if os.path.islink(path):
                value = ("link", os.readlink(path))
            elif os.path.isfile(path):
                with open(path, "rb") as handle:
                    value = ("file", handle.read())
            else:
                value = ("other", None)
            found[os.path.relpath(path, root)] = value
    return found


fixture, workspace, what = sys.argv[1:4]
if what == "changed":
    a, b = tree(fixture), tree(workspace)
    print("\n".join(sorted(p for p in set(a) | set(b) if a.get(p) != b.get(p))))
else:
    evidence = os.path.join(workspace, ".git", "sddflow")
    if os.path.isdir(evidence):
        for name in sorted(tree(evidence)):
            if not name.endswith(".md") and os.path.basename(name) != "ledger.jsonl":
                print(os.path.join(".git", "sddflow", name))
