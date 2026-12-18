#!/usr/bin/env bash
# Counsellor (staff) accounts only accept e-mails of one domain, checked in the app,
# the functions and firestore.rules. This replaces the original domain in all of them
# and in their tests. Usage: scripts/set-staff-domain.sh yourorg.org
set -euo pipefail
D="${1:?usage: $0 yourorg.org}"
[[ "$D" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]] || { echo "not a domain: $D" >&2; exit 1; }
cd "$(dirname "$0")/.."
files=$(grep -rli 'ayudaenaccion' firestore.rules firestore-tests/rules.test.js functions/aea.js functions/aea.test.js app/lib app/test || true)
[ -n "$files" ] || { echo "Nothing to change: the domain was already replaced."; exit 0; }
R="${D//./[.]}"
perl -pi -e "s/ayudaenaccion\[\.\]org/$R/gi; s/ayudaenaccion\.org/$D/gi" $files
echo "Staff domain set to @$D in:"; echo "$files"
echo "Also check the support address correoOtraOrganizacion in app/lib/ui/screens/registro.dart."
