from contextlib import contextmanager
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory


@contextmanager
def check_fixture(output, evidence_names):
    with TemporaryDirectory(prefix="fixtures-", dir=output) as path:
        fixture = Path(path)
        print(f"Temporary check data: {fixture}", flush=True)
        try:
            yield fixture
        finally:
            for name in evidence_names:
                source = fixture / name
                if source.is_file():
                    shutil.copy2(source, output / name)
