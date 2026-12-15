#!/usr/bin/env python3
"""Validate canonical task records, global order, hashes, and projections."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from task_records import validate_repository


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", default=".")
    parser.add_argument("--skip-projections", action="store_true")
    args = parser.parse_args()
    result = validate_repository(Path(args.repo), verify_projections=not args.skip_projections)
    print(json.dumps(result, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

