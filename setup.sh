#!/bin/bash
# setup.sh — Ensure Cauldron framework is available for Crucible Works
set -e

CAULDRON_DIR="${CAULDRON_DIR:-../cauldron}"

if [ ! -d "$CAULDRON_DIR" ]; then
  echo "Cloning Cauldron framework..."
  git clone https://github.com/ckluis/cauldron.git "$CAULDRON_DIR"
else
  echo "Cauldron framework found at: $CAULDRON_DIR"
fi

echo ""
echo "Setup complete."
echo "  Cauldron: $CAULDRON_DIR"
echo "  Run tests: sbcl --script run-tests.lisp --unit"
