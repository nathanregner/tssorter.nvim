#!/usr/bin/env bash
set -e

cd "$(dirname "$0")"

nvim --headless -u tests/minimal_init.lua \
  -c "PlenaryBustedDirectory tests/plenary/ {minimal_init = 'tests/minimal_init.lua'}"
