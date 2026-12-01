#!/usr/bin/env bash
# Resolve the SpecWeaver release tarball URL for a supported version selector.
#
#   latest    -> the stable asset of the newest release
#   vX.Y.Z    -> the pinned tarball for that release tag
#
# Anything else is rejected before any network access, so a typo cannot install
# an unexpected artifact.
set -euo pipefail

readonly repo="WMordy/SpecWeaver"
version="${1:-}"

case "${version}" in
  latest)
    printf '%s\n' "https://github.com/${repo}/releases/latest/download/specweaver.tgz"
    ;;
  *)
    if [[ ! "${version}" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
      printf 'error: unsupported SpecWeaver version "%s"; use "latest" or a tag like "v1.0.0"\n' "${version}" >&2
      exit 1
    fi
    printf '%s\n' "https://github.com/${repo}/releases/download/${version}/specweaver-${version#v}.tgz"
    ;;
esac
