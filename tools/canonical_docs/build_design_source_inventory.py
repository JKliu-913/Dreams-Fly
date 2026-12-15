#!/usr/bin/env python3
"""Build a deterministic candidate-source inventory from declared discovery roots."""

from __future__ import annotations

import argparse
from pathlib import Path

from validate_design_source_coverage import build_inventory, canonical_json, read_json


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    inventory = build_inventory(args.repo.resolve(), read_json(args.plan.resolve()))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(canonical_json(inventory))


if __name__ == "__main__":
    main()

