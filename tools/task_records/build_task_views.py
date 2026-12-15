#!/usr/bin/env python3
"""Rebuild all human and machine projections from canonical task records."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from task_records import build_views


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", default=".")
    args = parser.parse_args()
    print(json.dumps(build_views(Path(args.repo)), ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

