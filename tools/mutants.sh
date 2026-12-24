#!/bin/bash
# Copyright 2026 The unicoil contributors
# SPDX-License-Identifier: Apache-2.0

# Shows that unicoil's tests find defects: breaks one thing in each of many copies of the can, and checks that the test named for
# it fails, or for a table that conformance/ finds what is named for it wrong. The copies are packages of one build, which runs
# JOBS actions at a time (default 4).
#
#   tools/mutants.sh WORK [NAME...]
#
# WORK, which must not exist, gets the copies and the logs. NAMEs run only those mutants. DATA names the folder with Unicode's
# files, as for conformance/run.sh. The tests run with proofs off, since no contract says what Unicode has.

set -euo pipefail
root=$(dirname "$(dirname "$(realpath "$0")")")
[ $# -ge 1 ] || { echo "usage: $0 WORK [NAME...]" >&2; exit 2; }
[ ! -e "$1" ] || { echo "error: $1 exists" >&2; exit 1; }
data=${DATA:-$root/conformance/data}
"$root/conformance/fetch.sh" "$data"
data=$(realpath "$data")
mkdir -p "$1"
work=$(realpath "$1")
shift
only=" $* "
names=()
finders=()

is_wanted() { [ "$only" = "  " ] || [[ $only == *" $1 "* ]]; }

# copy NAME: a package with the can's code, whose proofs are off.
copy() {
  mkdir "$work/$1"
  cp -r "$root/src" "$root/specs" "$root/proofs" "$work/$1/"
  sed -E 's/^(rattle_library|rattle_test)\($/&\n    proved = False,/' "$root/BUILD.bazel" > "$work/$1/BUILD.bazel"
}

# conformance NAME: the program of conformance/ for the copy.
conformance() {
  mkdir -p "$work/$1/conformance/src"
  cp "$root/conformance/src/main.rt" "$work/$1/conformance/src/"
  sed -E "s/^rattle_binary\($/&\n    proved = False,/; s|@unicoil//:unicoil|//$1:unicoil|" "$root/conformance/BUILD.bazel" \
    > "$work/$1/conformance/BUILD.bazel"
}

# mutant NAME TEST FILE OLD NEW: OLD must be in FILE exactly once.
mutant() {
  local name=$1 test=$2 file=$3 old=$4 new=$5 source rest
  source=$(cat "$root/src/$file"; echo .)
  source=${source%.}
  rest=${source#*"$old"}
  [ "$rest" != "$source" ] || { echo "error: $name: $file has no such text" >&2; exit 1; }
  [ "${rest#*"$old"}" = "$rest" ] || { echo "error: $name: $file has that text more than once" >&2; exit 1; }
  grep -F "fn $test()" "$root/src/tests.rt" > /dev/null || { echo "error: $name: there is no test $test" >&2; exit 1; }
  is_wanted "$name" || return 0
  names+=("$name")
  finders+=("$test")
  copy "$name"
  printf '%s' "${source/"$old"/"$new"}" > "$work/$name/src/$file"
}

# table TABLE WRONG: two copies, in each of which one entry of the table differs: the third (or the last, if there are fewer) and
# the last. An integer differs by one, the last character of a text in one bit, and a name is another of the same table.
# conformance/ has to find what the pattern WRONG matches.
table() {
  local table=$1 wrong=$2 place name
  for place in third last; do
    name=${table,,}
    name=table-${name//_/-}-$place
    is_wanted "$name" || continue
    names+=("$name")
    finders+=("conformance:$wrong")
    copy "$name"
    conformance "$name"
    awk -v table="$table" -v place="$place" '
      function other(entry,    digits, bit) {
        if (entry ~ /^-?[0-9]+$/) return entry > 0 ? entry - 1 : entry + 1
        if (match(entry, /[0-9a-f]\}[^{]*$/)) {
          digits = "0123456789abcdef"
          bit = index(digits, substr(entry, RSTART, 1)) - 1
          return substr(entry, 1, RSTART - 1) substr(digits, (bit % 2 == 0 ? bit + 1 : bit - 1) + 1, 1) substr(entry, RSTART + 1)
        }
        if (entry ~ /^&/) return "&[Script::Unknown]"
        return ""
      }
      $0 ~ "^pub static " table ": " { inside = 1; print; next }
      inside && /^\];/ {
        # Commas inside brackets do not part entries.
        count = 0; depth = 0; entry = ""
        for (i = 1; i <= length(body); i++) {
          c = substr(body, i, 1)
          if (c == "[") depth++
          if (c == "]") depth--
          if (c == "," && depth == 0) { entries[++count] = entry; entry = "" } else if (c != " " || depth > 0) entry = entry c
        }
        chosen = place == "last" || count < 3 ? count : 3
        changed = other(entries[chosen])
        if (changed == "") for (i = 1; i <= count && changed == ""; i++) if (entries[i] != entries[chosen]) changed = entries[i]
        entries[chosen] = changed
        for (i = 1; i <= count; i++) print "    " entries[i] ","
        inside = 0; done = 1; print; next
      }
      inside { body = body $0; next }
      { print }
      END { exit !done }' "$root/src/tables.rt" > "$work/$name/src/tables.rt" ||
      { echo "error: src/tables.rt has no table $table" >&2; exit 1; }
    ! cmp -s "$root/src/tables.rt" "$work/$name/src/tables.rt" || { echo "error: $name changes nothing" >&2; exit 1; }
  done
}

cp "$root/MODULE.bazel" "$work/"
copy unbroken
conformance unbroken

# The tables.
any='general_category|combining_class|bidi_class|joining_type|east_asian_width|identifiers|properties of case'
for level in TOP MIDDLE LEAF; do
  table RECORD_$level "$any"
  table CANONICAL_$level 'nfd|characters that are every form of themselves'
  table COMPATIBILITY_$level 'nfkd|characters that are every form of themselves'
  table UPPER_$level uppercase
  table LOWER_$level lowercase
  table TITLE_$level titlecase
  table FOLD_$level folded
  table SCRIPT_$level script
  table EXTENSION_$level script_extensions
done
table RECORD_CATEGORY general_category
table RECORD_CLASS combining_class
table RECORD_BIDI bidi_class
table RECORD_JOINING joining_type
table RECORD_WIDTH east_asian_width
table RECORD_FLAGS 'identifiers|properties of case'
table CANONICAL_AT nfd
table CANONICAL_CHARS nfd
table COMPATIBILITY_AT nfkd
table COMPATIBILITY_CHARS nfkd
table PAIRS compose
table COMPOSED compose
for map in UPPER:uppercase LOWER:lowercase TITLE:titlecase FOLD:folded; do
  table "${map%:*}_STEP" "${map#*:}"
  table "${map%:*}_LONG" "${map#*:}"
done
table SCRIPTS script
table EXTENSIONS script_extensions

# Characters.
mutant page characters_have_their_properties lookup.rt 'top.get(code / 512)' 'top.get(code / 1024)'
mutant cell characters_have_their_properties lookup.rt 'page * 32 + code / 16 % 32' 'page * 32 + code / 16 % 16'
mutant flag identifiers_have_their_characters lookup.rt 'has(c, tables::XID_START)' 'has(c, tables::ID_START)'
mutant flag-continue identifiers_have_their_characters lookup.rt 'has(c, tables::XID_CONTINUE)' 'has(c, tables::ID_CONTINUE)'
mutant flag-dotted case_has_its_properties lookup.rt 'has(c, tables::SOFT_DOTTED)' 'has(c, tables::CASED)'
mutant own-script characters_have_scripts lookup.rt 'tables::SCRIPTS.get(own..own + 1)' 'tables::SCRIPTS.get(own..own)'
mutant listed-scripts characters_have_scripts lookup.rt 'if list != 0 {' 'if false {'
mutant script-code characters_have_scripts script.rt '"Narb"' '"Sarb"'
mutant group-letter categories_have_groups property.rt ' || self == GeneralCategory::ModifierLetter' ''
mutant group-cased categories_have_groups property.rt ' || self == GeneralCategory::TitlecaseLetter' ''
mutant group-mark categories_have_groups property.rt ' || self == GeneralCategory::EnclosingMark' ''
mutant group-number categories_have_groups property.rt ' || self == GeneralCategory::LetterNumber' ''
mutant group-punctuation categories_have_groups property.rt '| GeneralCategory::DashPunctuation' ''
mutant group-symbol categories_have_groups property.rt '| GeneralCategory::CurrencySymbol' ''
mutant group-separator categories_have_groups property.rt ' || self == GeneralCategory::LineSeparator' ''

# Case.
mutant longer-text some_mappings_are_longer case.rt "{ 2 } else { 3 }" "{ 2 } else { 2 }"
mutant longer-by-one some_mappings_are_longer case.rt "{ 2 } else { 3 }" "{ 3 } else { 3 }"
mutant title-is-upper a_title_has_letters_of_its_own case.rt 'tables::TITLE_LEAF.get(place(&tables::TITLE_TOP, &tables::TITLE_MIDDLE, c)).copied().unwrap_or(0);
    mapped(c, tables::TITLE_STEP.get(number as usize).copied().unwrap_or(0), &tables::TITLE_LONG)' \
  'tables::UPPER_LEAF.get(place(&tables::UPPER_TOP, &tables::UPPER_MIDDLE, c)).copied().unwrap_or(0);
    mapped(c, tables::UPPER_STEP.get(number as usize).copied().unwrap_or(0), &tables::UPPER_LONG)'
mutant folding-is-lower folding_is_full case.rt 'push(&mut out, folded(c));' 'push(&mut out, lowercase(c));'
mutant folding-is-simple folding_is_full case.rt '&tables::FOLD_LONG)' '&[])'
mutant upper-ascii text_changes_case case.rt 'return text.to_ascii_uppercase();' 'return String::from(text);'
mutant sigma-never a_sigma_that_ends_a_word_is_final case.rt "if c == 'Σ' && is_in_word" "if false && is_in_word"
mutant sigma-alone a_sigma_that_ends_a_word_is_final case.rt "c == 'Σ' && is_in_word && " "c == 'Σ' && "
mutant sigma-inside a_sigma_that_ends_a_word_is_final case.rt ' && !goes_on(text.get(at.saturating_add(2)..).unwrap_or(""))' ''
mutant sigma-itself a_sigma_that_ends_a_word_is_final case.rt 'at.saturating_add(2)' 'at'
mutant sigma-ignorable-before a_sigma_that_ends_a_word_is_final case.rt '        if !is_case_ignorable(c) {
            is_in_word' '        if true {
            is_in_word'
mutant sigma-ignorable-after a_sigma_that_ends_a_word_is_final case.rt '        if !is_case_ignorable(c) {
            return' '        if true {
            return'

# Composition and decomposition.
mutant syllable-first syllables_have_no_table decompose.rt 'code < SYLLABLE ||' 'code <= SYLLABLE ||'
mutant syllable-last syllables_have_no_table decompose.rt 'code >= SYLLABLE + SYLLABLES' 'code > SYLLABLE + SYLLABLES'
mutant trailing-by-one syllables_have_no_table decompose.rt 'TRAILING + index % TRAILINGS' 'TRAILING + 1 + index % TRAILINGS'
mutant vowel syllables_have_no_table decompose.rt 'index / TRAILINGS % VOWELS' 'index / TRAILINGS % 20'
mutant two-parts syllables_have_no_table decompose.rt 'if index % TRAILINGS == 0 {' 'if false {'
mutant leading-last syllables_have_no_table compose.rt 'a < LEADING + LEADINGS' 'a <= LEADING + LEADINGS'
mutant vowel-last syllables_have_no_table compose.rt 'b < VOWEL + VOWELS' 'b <= VOWEL + VOWELS'
mutant trailing-first syllables_have_no_table compose.rt 'b > TRAILING &&' 'b >= TRAILING &&'
mutant trailing-last syllables_have_no_table compose.rt 'b < TRAILING + TRAILINGS' 'b <= TRAILING + TRAILINGS'
mutant trailing-twice syllables_have_no_table compose.rt '(a - SYLLABLE) % TRAILINGS == 0' 'true'
mutant syllables-end syllables_have_no_table compose.rt 'a < SYLLABLE + SYLLABLES' 'a <= SYLLABLE + SYLLABLES'
mutant pair-order pairs_compose compose.rt 'a as u64 * 0x20_0000 + b as u64' 'b as u64 * 0x20_0000 + a as u64'
mutant compatibility-lost characters_decompose_in_full decompose.rt '        return canonical(c);' '        return None;'
mutant longest characters_decompose_in_full decompose.rt 'text.len() > 18' 'text.len() > 17'

# Normalization.
mutant order-none marks_are_put_in_order normalize.rt 'if end - at > 1 {' 'if false {'
mutant order-unstable marks_are_put_in_order normalize.rt 'sort_by_key(|item| item.class)' 'sort_by_key(|item| (item.class, item.c))'
mutant order-first-run marks_are_put_in_order normalize.rt 'at = end + 1;' 'at = items.len();'
mutant blocked-same a_mark_between_can_block normalize.rt 'last < item.class' 'last <= item.class'
mutant blocked-always a_mark_between_can_block normalize.rt ' || last < item.class' ''
mutant blocked-never a_mark_between_can_block normalize.rt 'out.len() == at + 1 || last < item.class' 'true'
mutant starter-any a_mark_between_can_block normalize.rt 'if item.class == 0 {
            starter' 'if true {
            starter'
mutant composed-kept text_has_four_forms normalize.rt '                    out[at] = c;
                    continue;' '                    out[at] = c;'
mutant kc-is-c text_has_four_forms normalize.rt 'composed(&compatibility_items(text))' 'composed(&canonical_items(text))'
mutant c-is-kc text_has_four_forms normalize.rt 'composed(&canonical_items(text))' 'composed(&compatibility_items(text))'
mutant kd-is-d text_has_four_forms normalize.rt 'text_of(&compatibility_items(text))' 'text_of(&canonical_items(text))'
mutant d-is-kd text_has_four_forms normalize.rt 'text_of(&canonical_items(text))' 'text_of(&compatibility_items(text))'
mutant is-c-bound text_has_four_forms normalize.rt "is_below(text, '\\u{300}')" "is_below(text, '\\u{2000}')"
mutant is-kc-bound text_has_four_forms normalize.rt "is_below(text, '\\u{a0}')" "is_below(text, '\\u{a1}')"
mutant is-d-order marks_are_put_in_order normalize.rt '(class != 0 && class < last) || canonical(c)' 'canonical(c)'
mutant is-d-same marks_are_put_in_order normalize.rt '(class != 0 && class < last) || canonical(c)' '(class != 0 && class <= last) || canonical(c)'
mutant is-d-letter marks_are_put_in_order normalize.rt '(class != 0 && class < last) || canonical(c)' '(class < last) || canonical(c)'
mutant is-d-composed text_has_four_forms normalize.rt ' || canonical(c).is_some()' ''
mutant is-kd-order marks_are_put_in_order normalize.rt '(class != 0 && class < last) || compatibility(c)' 'compatibility(c)'
mutant is-kd-letter marks_are_put_in_order normalize.rt '(class != 0 && class < last) || compatibility(c)' '(class < last) || compatibility(c)'
mutant is-kd-composed text_has_four_forms normalize.rt ' || compatibility(c).is_some()' ''

[ ${#names[@]} -gt 0 ] || { echo "error: no mutant has such a name" >&2; exit 1; }
status=0
(cd "$work" && "$root/tools/bazel.sh" test --keep_going --jobs="${JOBS:-4}" --test_output=errors //...) > "$work/build.log" 2>&1 || status=$?
(cd "$work" && "$root/tools/bazel.sh" shutdown)
log_of() { echo "$work/bazel-testlogs/$1/unicoil_test/test.log"; }

# Bazel's status is 3 when only tests fail. A broken table may fail no test, and with those alone the status can be 0.
[ "$status" = 3 ] || [ "$status" = 0 ] || { echo "error: the build ended with $status: see $work/build.log" >&2; exit 1; }
grep -E '^//unbroken:unicoil_test .*PASSED' "$work/build.log" > /dev/null ||
  { echo "error: the tests do not pass on the code as it is: see $work/build.log" >&2; exit 1; }

# The conformance program of each copy that has one, JOBS at a time.
for package in "$work"/*/conformance; do basename "$(dirname "$package")"; done |
  xargs -P "${JOBS:-4}" -I '{}' sh -c "'$work/bazel-bin/{}/conformance/conformance' '$data' > '$work/{}/conformance.log' 2>&1 || true"
grep -x 'all are right' "$work/unbroken/conformance.log" > /dev/null ||
  { echo "error: conformance/ finds something wrong in the code as it is: see $work/unbroken/conformance.log" >&2; exit 1; }

missed=0
for i in "${!names[@]}"; do
  name=${names[i]}
  finder=${finders[i]}
  if [[ $finder == conformance:* ]]; then
    if grep -E "^wrong +[0-9]+ +(${finder#conformance:})\$" "$work/$name/conformance.log" > /dev/null; then
      echo "found   $name: conformance/ finds it"
    else
      echo "MISSED  $name: see $work/$name/conformance.log"
      missed=1
    fi
  elif grep -E "$finder.*(FAILED|failed)|(FAILED|failed).*$finder" "$(log_of "$name")" > /dev/null; then
    echo "found   $name: the test $finder fails"
  else
    echo "MISSED  $name: the test $finder does not fail: see $(log_of "$name")"
    missed=1
  fi
done
[ $missed = 0 ] || exit 1
echo "every defect was found: ${#names[@]}"
