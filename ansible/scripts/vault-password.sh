#!/usr/bin/env bash
set -euo pipefail


: "${BWS_ACCESS_TOKEN:?BWS_ACCESS_TOKEN is not set}"

VAULT_UUID="1cec4c00-bba2-4f41-b4a0-b524007a8c1a"

bws secret get "$VAULT_UUID" | jq -er '.value | strings | select(length > 0)'
