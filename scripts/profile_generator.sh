#!/usr/bin/env bash
# Отдельная временная база в локальном проекте generator-check.
set -euo pipefail
cd "$(dirname "$0")/.."
compose=(docker compose -p retailco-generator-check -f docker-compose.generator-test.yml)
"${compose[@]}" up -d --wait postgres
pg=("${compose[@]}" exec -T postgres)
db="generator_profile_$(date +%s)_$$"
"${pg[@]}" createdb -U postgres "$db"
trap '"${pg[@]}" dropdb -U postgres "$db"' EXIT
psql=("${pg[@]}" psql -X -q -U postgres -d "$db" -v ON_ERROR_STOP=1)
"${psql[@]}" < sql/00_init_sources.sql
"${psql[@]}" < sql/01_generator.sql
"${psql[@]}" -c "SELECT version(), meta.seed_history(date '2026-09-01',90,5000,120,80)"
"${psql[@]}" < tests/generator_business_contracts.sql
"${psql[@]}" < tests/generator_consistency.sql
"${psql[@]}" -c "DO \$\$ BEGIN FOR i IN 1..61 LOOP PERFORM meta.simulate_day(date '2026-09-01'+i); END LOOP; END \$\$"
"${psql[@]}" < tests/generator_business_contracts.sql
"${psql[@]}" < tests/generator_consistency.sql
"${psql[@]}" < queries/generator_profile.sql
