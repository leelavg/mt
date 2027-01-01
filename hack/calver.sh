#!/usr/bin/env bash
set -euo pipefail

pattern='^[0-9]{2}\.(0[1-9]|1[0-2])\.(0|[1-9][0-9]*)$'

case "${1:-}" in
    validate)
        if [[ $# -ne 2 || ! "$2" =~ $pattern ]]; then
            printf 'invalid CalVer tag: %s\n' "${2:-}" >&2
            exit 1
        fi
        ;;
    list)
        sort=${2:-version:refname}
        git tag --list --sort="$sort" | grep -E "$pattern" || true
        ;;
    latest-merged)
        if [[ $# -ne 2 ]]; then
            printf 'Usage: %s latest-merged COMMIT\n' "$0" >&2
            exit 2
        fi
        git tag --merged "$2" --list --sort=-version:refname |
            grep -E "$pattern" | head -n 1 || true
        ;;
    *)
        printf 'Usage: %s {validate TAG|list [SORT]|latest-merged COMMIT}\n' "$0" >&2
        exit 2
        ;;
esac
