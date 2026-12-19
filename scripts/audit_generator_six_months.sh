#!/usr/bin/env bash
set -euo pipefail
exec bash "$(dirname "$0")/audit_generator.sh" "${1:-2026-06-01}" 6
