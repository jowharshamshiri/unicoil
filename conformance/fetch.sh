#!/bin/bash
# Copyright 2026 The unicoil contributors
# SPDX-License-Identifier: Apache-2.0

# Puts the files of the Unicode Character Database 18.0.0 that this folder's programs read in FOLDER, each checked against
# its SHA-256:
#
#   conformance/fetch.sh FOLDER

set -euo pipefail
[ $# = 1 ] || { echo "usage: $0 FOLDER" >&2; exit 2; }
mkdir -p "$1"
cd "$1"

# fetch SHA256 PATH: a file that is there already is checked and kept.
fetch() {
  local file=${2##*/}
  if [ ! -f "$file" ]; then
    curl --fail --silent --show-error --location --output "$file.part" "https://www.unicode.org/Public/18.0.0/ucd/$2"
    echo "$1  $file.part" | sha256sum --check --quiet
    mv "$file.part" "$file"
  fi
  echo "$1  $file" | sha256sum --check --quiet
}

fetch 0736451de439ae7baf1425136617da495e09ee5afbe6e394374db7009ea08950 UnicodeData.txt
fetch 8538dea57c184f1ef3783885ea79677b10f6efa06423717157e63712f14d1ad2 SpecialCasing.txt
fetch a004797658a457bec4dc11683e39f69249ea3b595b752dbea6721c4c9f587b0d CaseFolding.txt
fetch f438f532e8737bb8a2702126cdf9c4af5e357c58c7acf9d9eb2fc7c1a1d955d6 PropList.txt
fetch 09c928886a178fcafd93c29e4bd59073a058e5a100b716d425cb563ab50f68c9 DerivedCoreProperties.txt
fetch 98ac7f67d985fe781e317f6182e885e94cabb0c314769e6dd73e48b226931ccd DerivedNormalizationProps.txt
fetch d9e23222522551348ea1ccfbb4f62efbf98982afb95840f8959c08ed992c5607 extracted/DerivedBidiClass.txt
fetch e2408ff2c92b175b0f7bf62c989bbb54c7b077528fe31f8d69b96fa09e7d61ed extracted/DerivedJoiningType.txt
fetch a0cf29eacd00cfcaec4381c6b7c281685f18dbb4e7ff82b4076ccb342ca839aa EastAsianWidth.txt
fetch 0071fd81b6aeae25f6e8bce8efec3066a6476a91b49bdb2f52dc76e817862a6a Scripts.txt
fetch 5c9d34a922f687726f2a8bcf57d49f905987e51f1b21b58c95a00fbe255cec23 ScriptExtensions.txt
fetch 06c4c8eaf7b0bf34abe73b113da1215bd784ac254d4c223600b90267caa4bbbd PropertyValueAliases.txt
fetch 25a50d816764b04abfb4a646d3eb2b2a803284c3873d9a06757b94fe4513dde3 NormalizationTest.txt
