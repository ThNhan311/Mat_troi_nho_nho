#!/bin/bash
set -e
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    CREATE ROLE fitcenter_account_app WITH LOGIN PASSWORD '${FITCENTER_DB_PASS:-fitcenter_docker_pass}' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
    CREATE DATABASE fitcenter_account_1c8015a487d1_history_test OWNER fitcenter_account_app;
EOSQL
PGPASSWORD="${FITCENTER_DB_PASS:-fitcenter_docker_pass}" psql -v ON_ERROR_STOP=1 --username fitcenter_account_app --dbname fitcenter_account_1c8015a487d1_history_test -f /docker-seed/01-init.sql