"""Fetch public HKO source data; reject changes against the source manifest."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import json
from pathlib import Path
from urllib.request import urlopen

base = Path(__file__).resolve().parent / "data"
spec = json.loads((base / "sources.json").read_text(encoding="utf-8"))["hko"]

def download(name, record):
    path = base / name
    expected = record["sha256"]
    if path.is_file() and sha256(path.read_bytes()).hexdigest() == expected:
        return name
    with urlopen(record["url"], timeout=25) as response:
        if not response.geturl().startswith(("https://www.hko.gov.hk/", "https://data.weather.gov.hk/")):
            raise ValueError(f"{name}: unexpected redirect")
        data = response.read(1024 * 1024 + 1)
    if len(data) > 1024 * 1024 or sha256(data).hexdigest() != expected:
        raise ValueError(f"{name}: upstream file changed; review it before updating the pinned digest")
    temp = path.with_suffix(path.suffix + ".download")
    temp.write_bytes(data)
    temp.replace(path)
    return name

if __name__ == "__main__":
    with ThreadPoolExecutor(max_workers=4) as pool:
        for name in pool.map(lambda pair: download(*pair), spec.items()):
            print("Verified", name)
