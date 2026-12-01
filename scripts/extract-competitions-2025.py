"""Rebuild the 2025 catalog from the university's unchanged source PDF.

Requires pdfplumber in the local research environment; not a site dependency.
"""

import json
from collections import Counter
from pathlib import Path

import pdfplumber


source = Path("public/files/competition-catalog-2025.pdf")
destination = Path("app/data/competitions-2025.json")
records = []

with pdfplumber.open(source) as document:
    assert len(document.pages) == 24
    for page_index in range(8, 23):
        tables = document.pages[page_index].extract_tables()
        assert len(tables) == 1, (page_index + 1, len(tables))
        header, *rows = tables[0]
        assert header[:5] == ["序号", "组织单位", "类别", "竞赛名称", "主办单位"]
        for number, raw_organizers, level, raw_name, raw_host, ranked, audience in rows:
            identifier = int(number)
            # The source prints row 141's two units on separate lines without a separator.
            organizer_text = raw_organizers.replace("\n", "、") if identifier == 141 else raw_organizers.replace("\n", "")
            record = {
                "id": identifier,
                "name": raw_name.replace("\n", ""),
                "level": level,
                "organizers": organizer_text.split("、"),
                "host": raw_host.replace("\n", ""),
                "ranked": {"是": True, "否": False}[ranked],
                "audience": audience or None,
                "pdfPage": page_index + 1,
                "printedPage": page_index + 1,
            }
            records.append(record)

assert [item["id"] for item in records] == list(range(1, 225))
assert Counter(item["level"] for item in records) == {"A1": 3, "A2": 25, "B1": 83, "B2": 73, "C": 40}
assert all(item["name"] and item["host"] and all(item["organizers"]) for item in records)
destination.write_text(json.dumps(records, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"Wrote {len(records)} records to {destination}")
