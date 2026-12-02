#!/usr/bin/env bash
# Single source of truth for the secret patterns hook-guard.sh and diff-hygiene.sh scan for.
# POSIX ERE for grep -E; do not hand it to awk (old mawk lacks {n} intervals).
# shellcheck disable=SC2034
DW_SECRET_ERE='AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|-----BEGIN (RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{20,}|glpat-[A-Za-z0-9_-]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{35}|(sk|rk)_live_[0-9a-zA-Z]{24,}|(^|[^A-Za-z0-9_-])sk-[A-Za-z0-9_-]{32,}'
