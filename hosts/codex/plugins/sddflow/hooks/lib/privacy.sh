# Redact local paths on both channels without changing the hook's exit status.
_sddflow_redact() {
    local project package evidence line path escaped label i j
    local -a paths labels
    project="$(git rev-parse --show-toplevel 2>/dev/null)" || project="$PWD"
    project="${REPO:-$project}"
    package="$(cd "$HERE/.." 2>/dev/null && pwd -P)" || return 1
    evidence="${SDDFLOW_EVIDENCE_DIR:-$project/.git/sddflow}"
    paths=("$evidence" "$package" "$project" "${HOME:-}" "$PWD")
    labels=('<evidence>' '<package>' '<project>' '<project>' '<project>')
    # Nested paths must be processed before their parents.
    for ((i=1; i<${#paths[@]}; i++)); do
        path=${paths[i]} label=${labels[i]}
        for ((j=i; j>0 && ${#paths[j-1]}<${#path}; j--)); do
            paths[j]=${paths[j-1]} labels[j]=${labels[j-1]}
        done
        paths[j]=$path labels[j]=$label
    done
    while IFS= read -r line || [[ -n $line ]]; do
        for i in "${!paths[@]}"; do
            path=${paths[i]}
            [[ -n $path ]] || continue
            [[ $path != *[[:cntrl:]]* ]] || return 1
            escaped=${path//\\/\\\\}
            escaped=${escaped//\"/\\\"}
            line=${line//"$escaped"/"${labels[i]}"}
            line=${line//"$path"/"${labels[i]}"}
        done
        printf '%s\n' "$line"
    done
}
