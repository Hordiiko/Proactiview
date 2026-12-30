import argparse
from pathlib import Path


STORES = {
    "testflight": ("testflight-notes", 4000, {"pl": "pl", "en": "en-US"}),
    "google-play": ("google-play-release-notes", 480, {"pl": "pl-PL", "en": "en-US"}),
}


def read_notes(path, limit):
    text = path.read_text(encoding="utf-8").strip()
    if not text:
        raise ValueError(f"Plik {path} jest pusty.")
    if len(text) > limit:
        raise ValueError(f"Plik {path} zawiera {len(text)} znaków. Limit wynosi {limit}.")
    return text


def prepare_store(store, directory):
    prefix, limit, locales = STORES[store]
    root = Path(__file__).resolve().parents[1]
    # Sprawdź oba języki przed zapisaniem pierwszego pliku dla sklepu.
    notes = {
        locale: read_notes(root / f"{prefix}-{language}.txt", limit)
        for language, locale in locales.items()
    }
    if len({" ".join(text.casefold().split()) for text in notes.values()}) != len(notes):
        raise ValueError("Polski i angielski opis wydania mają tę samą treść.")
    if directory:
        directory.mkdir(parents=True, exist_ok=True)
        for locale, text in notes.items():
            (directory / f"whatsnew-{locale}").write_text(text, encoding="utf-8")
    for locale, text in notes.items():
        print(f"{store} {locale} — {len(text)}/{limit}")


parser = argparse.ArgumentParser()
parser.add_argument("--store", choices=STORES)
parser.add_argument("--output-dir", type=Path)
parser.add_argument("--max-chars", type=int)
parser.add_argument("--notes-file", type=Path)
args = parser.parse_args()

try:
    if args.store:
        if args.notes_file or args.max_chars is not None:
            parser.error("Dla sklepu pliki i limity są określone przez --store.")
        prepare_store(args.store, args.output_dir)
    else:
        if args.output_dir:
            parser.error("Opcja --output-dir wymaga wskazania sklepu przez --store.")
        path = args.notes_file or Path(".github/testflight-notes-pl.txt")
        print(read_notes(path, args.max_chars if args.max_chars is not None else 4000))
except (OSError, ValueError) as error:
    parser.error(str(error))
