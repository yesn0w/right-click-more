#!/usr/bin/env python3
"""Generate the app's original blank OOXML resources with document authoring libraries."""
from pathlib import Path
from docx import Document
from openpyxl import Workbook
from pptx import Presentation
root = Path(__file__).resolve().parents[1] / "Sources/RightClickMoreCore/Resources/BlankDocuments"
root.mkdir(parents=True, exist_ok=True)
Document().save(root / "Blank.docx")
Workbook().save(root / "Blank.xlsx")
Presentation().save(root / "Blank.pptx")
print(root)
