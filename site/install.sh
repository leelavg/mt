#!/bin/sh
set -eu

tmp=$(mktemp "${TMPDIR:-/tmp}/mt-install.XXXXXX")
trap 'rm -f "$tmp"' 0
curl -fsSL https://raw.githubusercontent.com/leelavg/mt/main/install.sh -o "$tmp"
sh "$tmp" "$@"
