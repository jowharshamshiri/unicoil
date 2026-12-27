# Working on unicoil

| Folder | Holds |
|---|---|
| `rack.toml.wstemplate` | The can's name, toolchain, description and needs. Each commit writes `rack.toml` from it, with the commit's version: change this file, not `rack.toml` |
| `rack.toml` | The can's manifest. `rack lock` writes `MODULE.bazel` and `BUILD.bazel` from it |
| `src/`, `specs/`, `proofs/` | The can's source, what its functions may do, and their proofs. `src/tables.rt` and `src/script.rt` are generated |
| `conformance/` | The program that makes those two files from Unicode's, and the one that compares unicoil with them |
| `limits/` | A crate that proves that it only allocates, and calls every public function of unicoil |
| `tools/` | `bazel.sh`, which builds those programs from this repository, and `mutants.sh`, which breaks the can in many places and checks that each defect is found |

You need rack, the project tool of RattleRack, and its toolchain 0.27.376. Before a change is done:

```sh
rack lock && rack test        # every proof, and the tests
conformance/run.sh            # the tables, and every character
(cd limits && ../tools/bazel.sh build //:limits)   # callers can prove their limits
tools/mutants.sh /tmp/unicoil-mutants              # the tests find defects
```

The can holds the first three rows, `README.md`, `LICENSE` and `NOTICE`: `rack can list` shows what is in it.

## Move to another version of Unicode

1. In `conformance/fetch.sh`, change the version in the address, and each SHA-256 after you have read the new file.
2. Change the version in `conformance/table/src/main.rt`, in `README.md` and in `rack.toml.wstemplate`.
3. Run `conformance/run.sh --table`, which writes the two files anew. It stops at anything that it does not know, such as a new condition in
   SpecialCasing.txt.
4. Run the four checks above.
