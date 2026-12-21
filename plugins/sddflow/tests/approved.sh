# A synthetic complete Standard pair for the selected snapshot.
approved_pair() {
    local dir="$1/docs/specs"
    mkdir -p "$dir"
    cat >"$dir/issue-7-x.md" <<'EOF'
# Example
**Record ID:** example
**Version:** 1.0.0
**Human lead:** the human project lead
**Status:** Approved (2026-12-16, by the human project lead)
**Review level:** Standard
**Scope:** Change the example
**Reason:** Exercise the documented behavior
**Criteria:** Show the example
## Decisions
EOF
    echo '**Companion to:** issue-7-x.md, version 1.0.0' >"$dir/issue-7-x-human.md"
    git -C "$1" add docs/specs
}
