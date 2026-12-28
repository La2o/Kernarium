#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Rewrites this fork's source from its published releases. Its address never changes. Needs GH_TOKEN and GITHUB_REPOSITORY.
set -euo pipefail
work=$(mktemp -d)
url="https://github.com/$GITHUB_REPOSITORY/releases/download/feed/source.json"
gh api --paginate "repos/$GITHUB_REPOSITORY/releases?per_page=100" > "$work/releases.json"
python3 "$(dirname "$0")/update_source.py" "$work/releases.json" "$work/source.json" "$url"
gh release view feed --repo "$GITHUB_REPOSITORY" >/dev/null 2>&1 ||
  gh release create feed --repo "$GITHUB_REPOSITORY" --title "Source for Feather, AltStore and SideStore" \
    --notes "Add this source: $url" --latest=false
gh release upload feed "$work/source.json" --repo "$GITHUB_REPOSITORY" --clobber
echo "Source: $url"
