"""Import the original BNetzA edition-4 questions, SVGs and license unchanged.

Alternative texts come directly from the questions; the redundant separate
Alternativtexte.json is not imported.
50ohm metadata is imported separately with update_question_assets.dart. This
tool never changes edition 3 and refuses to overwrite different existing data.
"""

import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import xml.etree.ElementTree as ET
import zipfile


ARCHIVE_URL = (
    "https://www.bundesnetzagentur.de/SharedDocs/Downloads/DE/Sachgebiete/"
    "Telekommunikation/Unternehmen_Institutionen/Frequenzen/Amateurfunk/"
    "Fragenkatalog/PruefungsfragenZIPAuflage4.zip?__blob=publicationFile&v=3"
)
PDF_URL = (
    "https://www.bundesnetzagentur.de/SharedDocs/Downloads/DE/Sachgebiete/"
    "Telekommunikation/Unternehmen_Institutionen/Frequenzen/Amateurfunk/"
    "Fragenkatalog/PruefungsfragenAuflage4.pdf?__blob=publicationFile&v=2"
)


def questions_in(section):
    yield from section.get("questions", [])
    for child in section.get("sections", []):
        yield from questions_in(child)


def import_archive(archive_path, assets_root):
    raw_archive = archive_path.read_bytes()
    with zipfile.ZipFile(io.BytesIO(raw_archive)) as archive:
        members = [
            info for info in archive.infolist()
            if not info.is_dir()
            and PurePosixPath(info.filename).name != "Alternativtexte.json"
        ]

        def unique_member(filename):
            matches = [m for m in members if PurePosixPath(m.filename).name == filename]
            if len(matches) != 1:
                raise ValueError(f"Expected exactly one {filename}, found {len(matches)}")
            return matches[0]

        originals = {}
        provenance = {}
        for source, target in [
            ("fragenkatalog.json", "Questions.json"),
            ("README.txt", "README.txt"),
        ]:
            member = unique_member(source)
            data = archive.read(member)
            originals[target] = data
            provenance[target] = {
                "archive_member": member.filename,
                "sha256": hashlib.sha256(data).hexdigest(),
            }

        pictures = {}
        for member in members:
            path = PurePosixPath(member.filename)
            if path.suffix != ".svg":
                continue
            if path.parent.name != "svgs" or not re.fullmatch(r"[A-Z]{2}\d{3}_[qabcd]", path.stem):
                raise ValueError(f"Unexpected SVG name: {member.filename}")
            if path.stem in pictures:
                raise ValueError(f"Duplicate SVG: {path.name}")
            data = archive.read(member)
            if ET.fromstring(data).tag != "{http://www.w3.org/2000/svg}svg":
                raise ValueError(f"Not an SVG document: {path.name}")
            pictures[path.stem] = data
        if len(members) != len(originals) + len(pictures):
            raise ValueError("Archive contains unexpected or duplicate files")

    catalog = json.loads(originals["Questions.json"].decode("utf-8-sig"))
    metadata = catalog["metadata"]
    if not metadata["edition"].startswith("4. Auflage"):
        raise ValueError("This importer only accepts edition 4")
    questions = list(questions_in(catalog))
    if not questions:
        raise ValueError("The question catalog is empty")
    ids = set()
    referenced_pictures = set()
    for question in questions:
        number = question["number"]
        if not re.fullmatch(r"[A-Z]{2}\d{3}", number) or number in ids:
            raise ValueError(f"Invalid or duplicate question number: {number}")
        ids.add(number)
        if question["class"] not in ("1", "2", "3"):
            raise ValueError(f"Invalid class for {number}")
        if not isinstance(question["question"], str) or not question["question"].strip():
            raise ValueError(f"Missing question text for {number}")
        for answer in "abcd":
            text = question[f"answer_{answer}"]
            if not isinstance(text, str) and text is not None:
                raise ValueError(f"Invalid answer text: {number}/{answer}")
            if not text and not question.get(f"picture_{answer}"):
                raise ValueError(f"Answer has neither text nor picture: {number}/{answer}")
        pairs = [("picture_question", "alt")]
        pairs.extend((f"picture_{a}", f"alt_{a}") for a in "abcd")
        for picture_key, alt_key in pairs:
            picture = question.get(picture_key)
            if picture is None:
                continue
            if not isinstance(picture, str) or picture not in pictures:
                raise ValueError(f"Missing picture: {number}/{picture_key}")
            alt = question.get(alt_key)
            if not isinstance(alt, str) or not alt.strip():
                raise ValueError(f"Missing authoritative alternative text: {number}/{alt_key}")
            referenced_pictures.add(picture)
    if referenced_pictures != pictures.keys():
        raise ValueError(f"Unreferenced pictures: {sorted(pictures.keys() - referenced_pictures)}")

    source = {
        "source_url": ARCHIVE_URL,
        "archive_sha256": hashlib.sha256(raw_archive).hexdigest(),
        "original_files": provenance,
        "question_count": len(questions),
        "svg_count": len(pictures),
        "edition_label": "4. Auflage, Dezember 2026",
        "valid_from": "2027-04-01",
        "validity_source_url": PDF_URL,
        "metadata_note": (
            "The original JSON metadata is preserved without correction. "
            "The edition label and validity above follow the official PDF "
            "(foreword, printed page 2)."
        ),
    }
    originals["source.json"] = (json.dumps(source, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    files = {
        **{assets_root / "questions4" / name: data for name, data in originals.items()},
        **{assets_root / "svgs4" / f"{name}.svg": data for name, data in pictures.items()},
    }
    # Check every target before writing, including on an idempotent rerun.
    for target, data in files.items():
        if target.exists() and target.read_bytes() != data:
            raise FileExistsError(f"Refusing to overwrite changed file: {target}")
    for target, data in files.items():
        if not target.exists():
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)

    print(f"Imported {len(questions)} questions and {len(pictures)} SVGs unchanged.")
    print("Alternative texts are complete in Questions.json; no separate alternative-text file imported.")
    print(f"Original valid_from: {metadata.get('valid_from')}; official PDF: {source['valid_from']}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, help="Downloaded BNetzA edition-4 ZIP")
    parser.add_argument("--assets-root", type=Path, default=Path(__file__).resolve().parents[1] / "assets")
    args = parser.parse_args()
    import_archive(args.archive, args.assets_root)


if __name__ == "__main__":
    main()
