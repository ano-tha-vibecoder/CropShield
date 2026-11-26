"""Checks store/listing_en.md against Play's length limits.

    python store/check_listing.py
"""
import os
import re
import sys

LIMITS = {"App name": 30, "Short description": 80, "Full description": 4000}

text = open(os.path.join(os.path.dirname(__file__), "listing_en.md"), encoding="utf-8").read()
ok = True
for title, limit in LIMITS.items():
    m = re.search(rf"^## {title}.*?\n\n(.*?)(?=\n## |\Z)", text, re.S | re.M)
    body = m.group(1).strip()
    n = len(body)
    flag = "OK " if n <= limit else "TOO LONG"
    ok &= n <= limit
    print(f"{flag} {title}: {n}/{limit}")
sys.exit(0 if ok else 1)
