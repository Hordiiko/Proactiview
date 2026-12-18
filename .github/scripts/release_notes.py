import argparse
from pathlib import Path


parser = argparse.ArgumentParser()
parser.add_argument("--max-chars", type=int, default=4000)
parser.add_argument(
    "--notes-file",
    type=Path,
    default=Path(".github/testflight-notes-pl.txt"),
)
args = parser.parse_args()

notes = args.notes_file.read_text(encoding="utf-8").strip()
if not notes:
    parser.error(f"Plik notatek jest pusty: {args.notes_file}")
if len(notes) > args.max_chars:
    parser.error(
        f"Notatki mają {len(notes)} znaków, a limit wynosi {args.max_chars}: "
        f"{args.notes_file}"
    )

print(notes)
