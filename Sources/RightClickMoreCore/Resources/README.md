# Blank Office documents

[简体中文](README.zh-CN.md)

`BlankDocuments/Blank.docx`, `Blank.xlsx` and `Blank.pptx` are empty OOXML documents created with the libraries’ default document constructors. They contain no user content. The app builds from the checked-in files and does not require Python document libraries. To reproduce the files, use `scripts/generate_blank_documents.py`.

The recorded library versions are python-docx 1.2.0, openpyxl 3.1.5 and python-pptx 1.0.2. Their repositories provide the source and licenses. The project checks document structure with a bounded OOXML validator. The S2 validation record describes which files were opened in desktop Office apps. [python-docx](https://github.com/python-openxml/python-docx) · [openpyxl](https://foss.heptapod.net/openpyxl/openpyxl) · [python-pptx](https://github.com/scanny/python-pptx) · [S2 validation](../../../docs/S2-VALIDATION.md)
