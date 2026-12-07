# Verification of the Apple Silicon build

This page records how the arm64 build of STRUCTURE 2.3.4 and of the Structure
Frontend was checked against the official binaries, and what was found. It
applies to release `v2.3.4.post1`.

In short: the STRUCTURE engine built here from the unmodified official sources
produces output identical to the official macOS Intel binary on 15 out of 15
reference runs, and is statistically equivalent to the official Linux binary.
The Frontend was accepted by hand on JDK 21, 25 and 27; runs started from the
Frontend give the same output as the official binary run with the same
parameter files.

## Environment

| Item | Version |
|---|---|
| Machine | Apple M3 Ultra (arm64) |
| macOS | 27.0.1 |
| Compiler | Apple clang 21.0.0 (clang-2100.3.34.2), `-target arm64-apple-macos13 -std=gnu17` |
| Engine sources | `structure_kernel_source.tar.gz` v2.3.4, md5 `4e0591678cdbfe79347d272b5dceeda1`, not modified |
| Official Intel binary | `structure_mac_console.tar.gz` v2.3.4 (x86_64), run under Rosetta 2 |
| Official Linux binary | `structure_linux_console.tar.gz` v2.3.4 (ELF i386), run in `debian:stable-slim` linux/amd64 under Docker |
| JDKs (Frontend) | OpenJDK 21.0.13.1, 25.0.2 and 27.0.1.1 (Azul Zulu builds from conda-forge, arm64) |
| Repository state | `main` at commit `83949a1` |

`make verify` reports both native programs as `Mach-O 64-bit executable arm64`
(`bin/structure` and `library/neighbor/neighbor`).

## Reference runs (the oracle)

The reference data and every output file are kept on the
[`oracle/v2.3.4-testdata1`](https://github.com/ltalignani/structure-frontend/tree/oracle/v2.3.4-testdata1/oracle)
branch. The input is `testdata1` and the parameter files shipped with the
official v2.3.4 console packages (200 diploid individuals, 5 loci, one row per
allele copy, with individual label, population and PopFlag columns;
`BURNIN=10000`, `NUMREPS=20000`, `RANDOMIZE=0`). Every run uses a fixed seed:

```
structure -m mainparams -e <extra> -i testdata1 -o <out> -K <K> -N 200 -L 5 -D <seed>
```

| Run | Model | K | Seed |
|---|---|---|---|
| `o_K2_s2245` | admixture | 2 | 2245 |
| `o_K3_s7` | admixture | 3 | 7 |
| `o_noadm_s11` | no admixture (`NOADMIX=1`) | 2 | 11 |
| `o_pop_s13` | prior population information (`USEPOPINFO=1`) | 2 | 13 |
| `o_loc_s17` | location prior (`LOCPRIOR=1`) | 2 | 17 |
| `rep_K2_s1` to `rep_K2_s10` | admixture, 10 replicates | 2 | 1 to 10 |

Output files must be named with relative paths and the runs started from the
folder that holds the parameter files: the output file echoes the `-o` path in
its parameter summary, so absolute paths make otherwise identical files differ.

### Against the official macOS Intel binary

The engine built by `make engine` gives **15 of 15 output files identical** to
those of the official Intel binary, byte for byte, once the
`Command line arguments` line (which records the program path) is removed. This
was checked twice: on the first arm64 build, and again on the engine built from
`main` at `83949a1`.

### Against the official Linux binary

The Linux binary draws different random numbers (glibc `rand()` differs from
the macOS one), so its chains differ from the start and only a statistical
comparison makes sense. Over the 10 replicates at K = 2:

| | Ln P(D), mean ± sd |
|---|---|
| arm64 | -3968.16 ± 0.80 |
| Linux i386 | -3968.12 ± 0.83 |

The largest mean membership proportion of each predefined population agrees to
within 0.002.

## Frontend acceptance

The Frontend JAR from `build/Structure.app` (built with `make app`) was started
from the home folder, so that no file was found through the working directory,
once with each JDK. On each, a person went through the following checklist on
screen, and all items passed on all three JDKs:

1. Create a project from `testdata1` with the wizard (200 individuals, 5 loci,
   ploidy 2, missing value -9, label, PopData and PopFlag columns).
2. Open the Run dialog and check that its buttons are fully visible.
3. Run the admixture model at K = 3 (burn-in 10 000, 20 000 reps, seed 3) and
   watch the run-time plots.
4. Open the result plots: Bar, Data (Fst, Alpha, Likelihood, Ln P(D)),
   Histogram, Triangle and Tree (Neighbor).
5. Open the JAS plot properties dialog (right click on a plot).
6. Quit, start again and reopen the project.

What was checked besides the screen:

- The console logs of the three sessions contain no exception.
- The three runs give the same result (Ln P(D) = -4003.8, mean ln likelihood
  = -3870.7).
- Each run file written by the Frontend was rerun with the official Intel
  binary under Rosetta 2, using the `mainparams` and `extraparams` the Frontend
  had written: the outputs are identical to the Frontend's, apart from the
  lines that hold file paths (`Command line arguments`, `Input File`,
  `DATAFILE=`).
- Neighbor ran once per session, in its temporary working folder, and the
  three trees are identical: `(_2:0.00195,_3:0.06435,_1:0.01085);`.

An earlier pass of the same checklist, on JDK 21 and 25 with the Frontend
only recompiled for Java 17 (before the portability changes), had already
given output identical to the official binary for runs at K = 2 and K = 3.

## Reproducing the engine check

From a clone of this repository, on an Apple Silicon Mac with the Xcode command
line tools:

```bash
make engine                       # downloads, checks and compiles bin/structure
REPO=$PWD
git fetch origin oracle/v2.3.4-testdata1
WORK=$(mktemp -d)
git archive origin/oracle/v2.3.4-testdata1 oracle | tar -x -C "$WORK"
cd "$WORK/oracle/params"
run() { "$REPO/bin/structure" -m mainparams -e "$2" -i testdata1 -o "$1" \
          -K "$3" -N 200 -L 5 -D "$4" >/dev/null; }
run o_K2_s2245  extraparams 2 2245
run o_K3_s7     extraparams 3 7
run o_noadm_s11 extra_noadm 2 11
run o_pop_s13   extra_pop   2 13
run o_loc_s17   extra_loc   2 17
for s in 1 2 3 4 5 6 7 8 9 10; do run rep_K2_s$s extraparams 2 $s; done
for f in ../macos_x86_64/*_f; do
  diff -q <(grep -v 'Command line arguments' "$f") \
          <(grep -v 'Command line arguments' "$(basename "$f")") >/dev/null \
    && echo "same      $(basename "$f")" || echo "DIFFERENT $(basename "$f")"
done
```

All 15 lines should read `same`.

## Limits of this verification

- Only `testdata1` was used. It covers the admixture, no-admixture,
  population-information and location-prior models, but not linkage
  (`LINKAGE=1`), phase information, recessive alleles or haploid data.
- The engine was checked on one machine and one compiler version. Identical
  output is expected on other Apple Silicon Macs, but was not tested.
- The Frontend was checked by one person, on macOS only. It is plain Java and
  should run wherever a JDK 17 or later does, but Linux and Windows were not
  tried.
