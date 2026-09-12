"""Bundle the seven transparent sheets and their reproducible frame metadata."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parent
with ZipFile(root / "sanjeok_club_ingame_v1.zip", "w", ZIP_DEFLATED) as bundle:
    for path in sorted((root / "prepared").glob("*.png")):
        bundle.write(path, "sheets/" + path.name)
    for path in sorted((root / "prepared").glob("*_preview.gif")):
        bundle.write(path, "previews/" + path.name)
    bundle.write(root / "runtime_acceptance.json", "manifest.json")
    bundle.write(root / "packing_plan.json", "packing_plan.json")
    bundle.write(root / "README.md", "README.md")
    bundle.write(root / "QA_NOTES.md", "QA_NOTES.md")
print("sanjeok_package: ok")
