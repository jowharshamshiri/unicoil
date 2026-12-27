# unicoil

Unicode for Rattle programs, at version 18.0.0: the properties of characters, the four normalization forms, uppercase, lowercase and titlecase,
and case folding.

```rattle
use unicoil::{GeneralCategory, fold_case, general_category, nfc, nfd};

/// Whether two names are the same, however they are typed and in whatever case.
fn is_same_name(a: &str, b: &str) -> bool {
    nfc(&fold_case(&nfd(a))) == nfc(&fold_case(&nfd(b)))
}

/// The text without its accents: `Cafe` for `Café`.
fn without_accents(text: &str) -> String {
    let mut out = String::new();
    for c in nfd(text).chars() {
        if general_category(c) != GeneralCategory::NonspacingMark {
            out.push(c);
        }
    }
    out
}
```

## Interface

```rattle
pub const UNICODE_VERSION: (u8, u8, u8);                       // (18, 0, 0)

pub fn nfc(text: &str) -> String;                              // and nfd, nfkc, nfkd
pub fn is_nfc(text: &str) -> bool;                             // and is_nfd, is_nfkc, is_nfkd
pub fn canonical_decomposition(c: char) -> Decomposition;
pub fn compatibility_decomposition(c: char) -> Decomposition;
pub fn compose(first: char, second: char) -> Option<char>;

pub fn to_uppercase(text: &str) -> String;
pub fn to_lowercase(text: &str) -> String;
pub fn fold_case(text: &str) -> String;
pub fn uppercase(c: char) -> CaseMapping;                      // and lowercase, titlecase, folded

pub fn general_category(c: char) -> GeneralCategory;
pub fn combining_class(c: char) -> u8;
pub fn bidi_class(c: char) -> BidiClass;
pub fn joining_type(c: char) -> JoiningType;
pub fn east_asian_width(c: char) -> EastAsianWidth;
pub fn script(c: char) -> Script;
pub fn script_extensions(c: char) -> &'static [Script];
pub fn is_id_start(c: char) -> bool;                           // and is_id_continue, is_xid_start, is_xid_continue
pub fn is_cased(c: char) -> bool;                              // and is_case_ignorable, is_soft_dotted

#[derive(Clone, Copy, Debug)]
pub struct CaseMapping;                                        // as_slice(&self) -> &[char], of 1 to 3
#[derive(Clone, Copy, Debug)]
pub struct Decomposition;                                      // as_slice(&self) -> &[char], of 1 to 18

// Each derives Clone, Copy, Debug, PartialEq and Eq, and has Unicode's long names: `UppercaseLetter`, `OldNorthArabian`.
pub enum GeneralCategory;                                      // 30; is_letter, is_cased_letter, is_mark, is_number,
                                                               // is_punctuation, is_symbol, is_separator
pub enum BidiClass;                                            // 23
pub enum JoiningType;                                          // 6
pub enum EastAsianWidth;                                       // 6
pub enum Script;                                               // 179; code() gives ISO 15924's four letters
```

## What each does

**Normalization.** One text can be written in several ways: `é` is one character, or an `e` and an accent. A normalization form is one of
them, so two texts mean the same if their forms are equal.

| | It writes a character | For |
|---|---|---|
| `nfc` | as one, where Unicode has it | storing and sending text |
| `nfd` | in its parts | working on accents |
| `nfkc`, `nfkd` | the same, but without what only its look says: `fi` for `ﬁ`, `2` for `²` | searching. It loses something, so do not store it in place of the text |

`is_nfc` and the others say whether the function would leave the text as it is. `canonical_decomposition` and `compatibility_decomposition` give the full
decomposition of one character, or the character itself, and `compose` the one that two make together.

**Case.** `to_uppercase` and `to_lowercase` map a text by Unicode's full mappings, which can be longer: `STRASSE` for `straße`. In lowercase, a `Σ`
that ends a word becomes `ς`. `fold_case` is for comparing without regard to case, and not for showing. `uppercase`, `lowercase`, `titlecase` and `folded` map one
character, whatever is around it.

Rattle's library has uppercase and lowercase too, by Unicode 17.0.0. They are here as well so that all four are of one version.

**Properties.** Each function gives what Unicode's property of that name says. A code point without a character has properties too: it is `Unassigned`, and its
`BidiClass` and `EastAsianWidth` are those that Unicode gives its range. `script_extensions` gives the scripts that a character is used with, or its script alone. The `is_xid_…` functions differ from the `is_id_…` ones in a few
characters, so that a normalized identifier is still one.

**There are no errors:** every text and character has an answer.

## Limits

| | |
|---|---|
| Input | None of its own. Memory is the limit |
| Output, in bytes | At most 3 times the input for `nfc`, `nfd`, uppercase and folding, 1.5 times for lowercase, and 11 times for `nfkc` and `nfkd` |
| Memory while normalizing | Beside the output, 8 bytes for each byte of the text, or for each character of its decomposition if those are more. The buffer doubles when it is full: then it is up to twice that, and up to three times while it moves, the old one and the new one together. Composing takes 4 more for each character of the decomposition |
| Time | Linear, but for a run of marks, which is sorted: n log n in its length. A property is a few reads |
| Size of a program | It has only the tables of the functions that it calls. `general_category` adds 33 KB, `nfc` 92, `nfkc` 125, and all together about 200 |

## What is proved

`rack build` checks these claims, with Rattle toolchain 0.27.376.

- **Total:** every function ends and does not panic, for every input. That does not cover running out of memory.
- **In bounds:** every index, slice and sum.
- **Lengths:** a `CaseMapping` has one to three characters, and a `Decomposition` one to eighteen.
- **Nothing beside their results:** the functions allocate, and read and write no file, clock or device (`specs/Allows.antt`). A crate that proves such a limit of
  itself can call them.

**Only tested:** that the answers are Unicode's. A table is as right as the program that made it, and no proof changes that. The repository's `conformance/` compares
unicoil with Unicode's own files:

- every property and mapping, on each of the 1,112,064 values of a `char`
- the 20,171 cases of NormalizationTest.txt in all four forms, and that every character which it does not list is its own form
- `compose`, on every pair of a character that begins a canonical decomposition and one that ends one
- the final sigma, on 19,530 texts

Rattle is experimental research software: a proof is checked by that toolchain, under the assumptions that the toolchain's proof report
states. A program built with proofs off has only the tests.

## Standard

The [Unicode Standard](https://www.unicode.org/versions/Unicode18.0.0/) 18.0.0 and its Character Database: sections 3.11 (normalization), 3.12 (Hangul) and 3.13
(case), and [UAX #15](https://www.unicode.org/reports/tr15/), [#9](https://www.unicode.org/reports/tr9/), [#11](https://www.unicode.org/reports/tr11/),
[#24](https://www.unicode.org/reports/tr24/) and [#31](https://www.unicode.org/reports/tr31/) for the properties.

A later Unicode can change answers, mostly for code points that had no character before. The form of a text whose characters all exist does not change.

## What it does not do

- Mappings of a single language: Turkish's dotted and dotless i, and Lithuanian's dots.
- Characters' names, numeric values, blocks and ages; sorting by a language's rules; breaking text into words, lines or what a reader sees as one character; laying
  out text of both directions.
- Normalizing a text in pieces. The forms of two texts, joined, need not be the form of the joined text.
- Finding names that only look alike, such as those with letters of another script.

## Licence

Apache-2.0. The tables are made from Unicode's files, whose licence is in `NOTICE`.
