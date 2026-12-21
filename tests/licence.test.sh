#!/usr/bin/env bash
# tests/licence.test.sh: spec 13 section 3. L1 both licence texts intact, L2 every plugin manifest carries the
# licence expression, L3 the README's Licence section, L4 the methodology guides keep CC0 and nothing else claims it.
# ROOT overrides the tree checked (the must-fail runs point it at a mutated copy). TAP output.
set -uo pipefail
ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
EXPR="MIT OR Apache-2.0"
# Pinned sha256 of each standard text without the two-line notice and Apache separator.
MIT_SUM=61757c61c7da8f28968ba1b3431e6d173460924d035ebe10133dba03ea2d42fd
APACHE_SUM=cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }

# Compare exact header bytes, including line breaks, before excluding fixed
# positions from the body checks. Never discard arbitrary matching lines.
notice() {
    printf '%s\n' 'Copyright © 2026 Jacob Leonard Crook.' 'Distributed by Daemoniorum, LLC.'
}
sum_mit() { { head -n 2 "$1" && tail -n +5 "$1"; } | sha256sum | cut -d' ' -f1; }
sum_apache() { tail -n +4 "$1" | sha256sum | cut -d' ' -f1; }

# L1
if [ -f "$ROOT/LICENSE-MIT" ] && [ "$(sum_mit "$ROOT/LICENSE-MIT")" = "$MIT_SUM" ]; then ok "L1 LICENSE-MIT matches the standard text"; else nok "L1 LICENSE-MIT missing or altered"; fi
if [ -f "$ROOT/LICENSE-APACHE" ] && [ "$(sum_apache "$ROOT/LICENSE-APACHE")" = "$APACHE_SUM" ]; then ok "L1 LICENSE-APACHE matches the standard text"; else nok "L1 LICENSE-APACHE missing or altered"; fi
if { printf 'MIT License\n\n'; notice; } | cmp -s - <(head -n 4 "$ROOT/LICENSE-MIT"); then
    ok "L1 LICENSE-MIT carries the exact owner and distributor notice"
else
    nok "L1 LICENSE-MIT owner or distributor notice missing or altered"
fi
if notice | cmp -s - <(head -n 2 "$ROOT/LICENSE-APACHE"); then
    ok "L1 LICENSE-APACHE carries the exact owner and distributor notice"
else
    nok "L1 LICENSE-APACHE owner or distributor notice missing or altered"
fi
if { notice; printf '\n'; } | cmp -s - <(head -n 3 "$ROOT/LICENSE-APACHE"); then
    ok "L1 LICENSE-APACHE separates its notice from the standard text"
else
    nok "L1 LICENSE-APACHE requires a blank line after the notice"
fi

# L2: one result per manifest; zero manifests is a failure, not a pass.
found=0
for m in "$ROOT"/plugins/*/.claude-plugin/plugin.json; do
    [ -e "$m" ] || continue; found=1
    p="$(basename "$(dirname "$(dirname "$m")")")"
    if [ "$(jq -r '.license // empty' "$m" 2>/dev/null)" = "$EXPR" ]; then ok "L2 $p manifest licence is exactly '$EXPR'"; else nok "L2 $p manifest licence is not exactly '$EXPR'"; fi
done
[ "$found" -eq 1 ] || nok "L2 no plugin manifests found"

# L2 (marketplace): every plugin entry carries the expression; the top level and metadata carry none (the schema has none there).
MK="$ROOT/.claude-plugin/marketplace.json"
if [ -f "$MK" ] && [ "$(jq '[.plugins[]] | length' "$MK" 2>/dev/null || echo 0)" -gt 0 ]; then
    miss="$(jq -r --arg e "$EXPR" '.plugins[] | select(.license != $e) | .name' "$MK" 2>/dev/null)"
    if [ -z "$miss" ]; then ok "L2 every marketplace entry carries '$EXPR'"; else nok "L2 marketplace entries without '$EXPR': $(echo $miss)"; fi
    if [ "$(jq 'has("license") or (.metadata | has("license"))' "$MK" 2>/dev/null)" = "false" ]; then ok "L2 marketplace top level and metadata carry no licence"; else nok "L2 marketplace top level or metadata carries a licence field"; fi
else nok "L2 marketplace manifest missing or lists no plugins"; fi

# L3
R="$ROOT/README.md"
sec="$(awk '/^## Licen[cs]e/{f=1;next} /^## /{f=0} f' "$R" 2>/dev/null)"
if [ -n "$sec" ] && grep -q 'MIT' <<<"$sec" && grep -q 'Apache' <<<"$sec" && grep -q 'CC0' <<<"$sec" && grep -qi 'contribution' <<<"$sec" && grep -qi 'both licen' <<<"$sec"; then ok "L3 README Licence section names both licences, CC0 and the contribution rule"; else nok "L3 README Licence section missing or incomplete"; fi

# L4. A notice describing the guide exception does not dedicate the plugin.
# Pin the complete private candidate notice. Changing even its scope text
# requires fresh review. Disclosure scanning stays independent.
if python3 -IB - "$ROOT" <<'PY'
import hashlib
import os
from pathlib import Path
import sys

root = Path(sys.argv[1])
notice_hash = 'a37881f4cbd950661b48a8ff2db545ebe3043067bf52aa8a7813e26ffd798e38'
claim = b'CC0 1.0 Universal'
sources = root/'docs/methodologies'
hosts = [root] + [root/'hosts'/name for name in ('codex', 'antigravity')
                  if (root/'hosts'/name/'plugins').exists()]
kits = {sources}
notices = set()
for host in hosts:
    plugin = host/'plugins/sddflow'
    if plugin.exists():
        kits.add(plugin/'methodologies')
        if any((plugin/f).exists() for f in ('NOTICE', 'LICENSE-MIT', 'LICENSE-APACHE')):
            notices.add(plugin/'NOTICE')

def require(condition):
    if not condition:
        sys.exit(1)

def unreadable(error):
    raise error

expected = {p.name for p in sources.glob('*.md') if p.name != 'README.md'}
require(expected)
for kit in kits:
    require({p.name for p in kit.glob('*.md') if p.name != 'README.md'} == expected)
for notice in notices:
    require(notice.is_file() and hashlib.sha256(notice.read_bytes()).hexdigest() == notice_hash)
for base in [sources, root/'.claude-plugin'] + [host/'plugins' for host in hosts]:
    require(base.is_dir() and not base.is_symlink())
    for folder, dirs, files in os.walk(base, onerror=unreadable):
        for name in dirs + files:
            path = Path(folder)/name
            require(not path.is_symlink())
            if name in dirs or path in notices:
                continue
            require(path.is_file())
            guide = path.parent in kits and name in expected
            require((claim in path.read_bytes()) == guide)
PY
then
    ok "L4 guides retain CC0 and only the reviewed sddflow notice describes the exception"
else
    nok "L4 check the guide set, CC0 scope and exact sddflow notice"
fi

exit $bad
