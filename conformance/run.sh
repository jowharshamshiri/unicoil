#!/bin/bash
# Copyright 2026 The unicoil contributors
# SPDX-License-Identifier: Apache-2.0

# Checks that src/tables.rt and src/script.rt are what table/ makes from Unicode's files, and that unicoil agrees with those files
# on every character and passes NormalizationTest.txt.
#
#   conformance/run.sh           fails if one of these does not hold
#   conformance/run.sh --table   writes the two files anew
#
# DATA names a folder for Unicode's files, which fetch.sh fills. By default they go in conformance/data, which git leaves alone.

set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
[ $# = 0 ] || [ "$*" = --table ] || { echo "usage: $0 [--table]" >&2; exit 2; }
data=${DATA:-$PWD/data}
./fetch.sh "$data"
made=$(mktemp -d)
trap 'rm -r "$made"' EXIT
../tools/bazel.sh build //table
bazel-bin/table/table "$data" "$made"
for file in tables.rt script.rt; do
  if [ "$*" = --table ]; then
    cp "$made/$file" "../src/$file"
  else
    cmp "$made/$file" "../src/$file" || { echo "error: src/$file is not what table/ makes from Unicode's files" >&2; exit 1; }
  fi
done
[ "$*" != --table ] || exit 0
../tools/bazel.sh build //:conformance
bazel-bin/conformance "$data"
