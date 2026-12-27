# Conformance

`run.sh` fetches the files below into `data/`, makes `src/tables.rt` and `src/script.rt` from them, and fails if the two in the repository
differ. Then it compares unicoil with the files, and fails if one answer is another. It needs an installed Rattle toolchain 0.27.376.

`run.sh --table` writes the two files anew.

| Program | Does |
|---|---|
| `table/` | Makes the tables |
| `src/main.rt` | Compares every property and mapping of every character, the final sigma, and NormalizationTest.txt. It shares no code with `table/` |

The files are those of the [Unicode Character Database 18.0.0](https://www.unicode.org/Public/18.0.0/ucd/), and `fetch.sh` pins each by its SHA-256. They are under the
Unicode licence, which `../NOTICE` has.

| File | For |
|---|---|
| UnicodeData.txt | Categories, combining classes, decompositions, simple case mappings |
| SpecialCasing.txt, CaseFolding.txt | The longer case mappings, and folding |
| PropList.txt, DerivedCoreProperties.txt | What a character has or has not |
| DerivedNormalizationProps.txt | What is excluded from composition |
| DerivedBidiClass.txt, DerivedJoiningType.txt, EastAsianWidth.txt, Scripts.txt, ScriptExtensions.txt | The property of that name |
| PropertyValueAliases.txt | The names of the values |
| NormalizationTest.txt | 20,171 cases of the four forms |
