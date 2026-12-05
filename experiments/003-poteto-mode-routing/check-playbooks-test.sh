#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CHECK="$ROOT/upstream/plugins/pstack/skills/poteto-mode/scripts/check-playbooks.mjs"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/valid/.agents/playbooks" "$TMP/broken/.agents/playbooks"

cat > "$TMP/valid/.agents/playbooks/custom-bug-fix.md" <<'EOF'
---
extends: bug-fix
when: Fixing a bug in this repository
---

- **After** "Verify on the same surface." Run `npm test` across all workspaces.
EOF

cat > "$TMP/broken/.agents/playbooks/drifted-bug-fix.md" <<'EOF'
---
extends: bug-fix, nonexistent-playbook
when: Fixing a bug with a drifted anchor
---

- **After** "This quoted text does not exist in bug-fix." Do something extra.
EOF

echo "=== Case A: valid project playbook ==="
node "$CHECK" "$TMP/valid"

echo "=== Case B: missing base + drifted anchor (expect exit 1) ==="
if node "$CHECK" "$TMP/broken"; then
  echo "UNEXPECTED EXIT 0" >&2
  exit 1
else
  echo "Confirmed non-zero exit on drifted/invalid project playbook."
fi
