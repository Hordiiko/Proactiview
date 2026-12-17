import argparse
import os
import subprocess


def git(*arguments):
    result = subprocess.run(
        ["git", *arguments],
        check=True,
        stdout=subprocess.PIPE,
        text=True,
        encoding="utf-8",
    )
    return result.stdout.strip()


parser = argparse.ArgumentParser()
parser.add_argument("--max-chars", type=int, default=4000)
args = parser.parse_args()

revision_range = "HEAD"
if os.environ.get("GITHUB_REF_TYPE") == "tag":
    current_tag = os.environ.get("GITHUB_REF_NAME", "")
    try:
        previous_tag = git("describe", "--tags", "--abbrev=0", f"{current_tag}^")
        revision_range = f"{previous_tag}..{current_tag}"
    except subprocess.CalledProcessError:
        revision_range = current_tag

subjects = git("log", revision_range, "--no-merges", "--pretty=%s", "-n", "50").splitlines()
entries = [f"- {subject}" for subject in subjects if subject.strip()]
if not entries:
    entries = ["- Test build generated from the current main branch."]

selected = []
for entry in entries:
    candidate = "\n".join([*selected, entry])
    if len(candidate) > args.max_chars:
        break
    selected.append(entry)

if not selected:
    selected = [entries[0][: args.max_chars]]
print("\n".join(selected))
