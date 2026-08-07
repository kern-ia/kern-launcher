#!/usr/bin/env bash
# Warns (non-fatal) about missing optional prerequisites for the OCR extraction skill.
# Sourced by dev-launch.command; also runnable standalone.
set -euo pipefail

warned=0

if ! command -v python3 >/dev/null 2>&1; then
  echo "warning: python3 not found — courtage-extraction's OCR skill will fail to run" >&2
  warned=1
fi

if ! command -v tesseract >/dev/null 2>&1; then
  echo "warning: tesseract not found — install with:" >&2
  echo "  brew install tesseract tesseract-lang && pip install pytesseract pymupdf" >&2
  warned=1
fi

if [ "$warned" = "1" ]; then
  echo "(these only matter if you exercise the OCR document-extraction path — everything else works without them)" >&2
fi

exit 0
