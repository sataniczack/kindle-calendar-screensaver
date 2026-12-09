"""Rebuild the v1.7 -> v1.7.1 upgrade files. Never writes to a Kindle."""
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import argparse

root = Path(__file__).resolve().parent.parent
files = {n:root/"plugin"/n for n in ("native-daily-v4.sh", "main.lua", "config.xml")}
files.update({n:root/"upgrade"/n for n in ("Install-KindleCalendarDual.ps1", "使用说明.txt")})
if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zip", type=Path)
    dest = parser.parse_args().zip
    installer = files["Install-KindleCalendarDual.ps1"].read_text(encoding="utf-8-sig")
    for n in ("native-daily-v4.sh", "main.lua", "config.xml"):
        if sha256(files[n].read_bytes()).hexdigest() not in installer:
            raise SystemExit(f"{n}: checksum differs from the installer manifest")
    with ZipFile(dest, "x", compression=ZIP_DEFLATED) as output:
        for name, path in files.items():
            output.write(path, name)
    print(f"{sha256(dest.read_bytes()).hexdigest()}  {dest.name}")
