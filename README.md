# Structure Frontend

A Java Swing desktop application providing a graphical interface for the [STRUCTURE](https://web.stanford.edu/group/pritchardlab/structure.html) population genetics software. It allows users to configure simulation parameters, launch STRUCTURE runs, and visualize results through various plots (FST, Alpha, Likelihood, LnPD, Recombination, sampling ratio, phylogenetic trees).

> This is an unofficial, modified redistribution of the STRUCTURE 2.3.4 frontend, made with the permission of Jonathan Pritchard. It is not maintained or endorsed by the Pritchard lab. The official page is https://web.stanford.edu/group/pritchardlab/structure.html.

## Citation

If you use STRUCTURE, cite the original papers, not this repository:

- Pritchard JK, Stephens M, Donnelly P (2000). Inference of population structure using multilocus genotype data. *Genetics* 155:945-959.

Depending on the models used, also cite Falush et al. (2003, *Genetics* 164:1567-1587), Falush et al. (2007, *Molecular Ecology Notes* 7:574-578) and Hubisz et al. (2009, *Molecular Ecology Resources* 9:1322-1332). Full references are in [NOTICE](NOTICE).

## Licence

The original STRUCTURE code has no licence; redistribution of modified versions is permitted by its author. Changes made in this repository are under the MIT License. PHYLIP (`library/neighbor`) keeps its own non-commercial terms. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

## Requirements

- A **JDK 17 or later** (tested with 21, 25 and 27). On macOS, install it system-wide (for example Eclipse Temurin for Apple Silicon) so that `Structure.app` can find it.
- **clang** and **make** (Xcode Command Line Tools: `xcode-select --install`).
- `curl`, only for `make engine` (downloads the official STRUCTURE engine sources).

## Build and run

```bash
make            # Frontend JAR (class/Structure.jar) and Neighbor
make engine     # STRUCTURE engine: official sources, md5-checked, built as bin/structure
make run        # start the Frontend
make app        # self-contained build/Structure.app (Frontend, Neighbor, engine)
make verify     # check that the native binaries are arm64
```

To use a specific JDK, pass `JAVA_HOME=/path/to/jdk` to `make`.

`build/Structure.app` can be copied to `/Applications`. It is not signed: the first time, open it, close the warning, then click **Open Anyway** in System Settings → Privacy & Security (on macOS 13 and 14, right-click the app and choose **Open**). It looks for a JDK 17 or later registered with macOS and shows an alert if there is none.

### Verification

The engine built by `make engine` gives output identical to the official macOS Intel binary on 15 reference runs, and the Frontend was checked by hand on JDK 21, 25 and 27. See [docs/VERIFICATION.md](docs/VERIFICATION.md) for the protocol, the results and how to repeat the engine check.

### Where the Frontend looks for its files

The installation directory holds `images/`, `library/neighbor/` and, optionally, `bin/structure`. It is taken from the `STRUCTURE_HOME` environment variable if set, otherwise from the location of the Frontend JAR (the repository root, or `Structure.app/Contents/Resources`). The working directory does not matter.

The STRUCTURE engine is looked up in `<installation directory>/bin/structure`, then as `structure` on the `PATH` (for example a conda installation). Neighbor runs in a temporary folder, so the installation directory can be read-only.

---

## Project structure

```
structure-frontend/
├── Makefile                     # Build (Frontend, Neighbor, engine, app)
├── class/Structure.jar          # Frontend JAR (built, not versioned)
├── bin/structure                # STRUCTURE engine (built by `make engine`, not versioned)
├── third_party/                 # Free JAS plotting library and TableLayout (see third_party/README.md)
├── library/neighbor/            # PHYLIP neighbor-joining C source and its Makefile
├── packaging/Structure.app/     # Template of the macOS application bundle
├── Controller/                  # Java: application logic
├── Gui/                         # Java: UI components, dialogs, wizards
├── Obj/                         # Java: data models (NProjObj, NSimObj, ObjIO)
├── Plot/                        # Java: plot managers (FST, Alpha, Likelihood…)
├── Graph/ Tree/ Triangle/       # Java: custom 2D charting engines
├── Proc/AppProc.java            # Java: thread running the STRUCTURE engine
├── Loader/                      # Java: result file parser
├── Postscript/                  # Java: PostScript export
├── Util/InstallDir.java         # Java: installation directory, engine and Neighbor lookup
└── images/                      # Application icons
```

---

## ARM64 port — changes made

### `library/neighbor/Makefile` — rewritten

The original Makefile used `gcc` with no architecture target and enabled X11 (`-DX`), which is incompatible with Apple Silicon. The Makefile was replaced with an ARM64-targeted build:

| Setting | Old | New |
|---|---|---|
| Compiler | `gcc` | `clang` |
| Target | *(none)* | `-target arm64-apple-macos13` |
| X11 flag | `-DX` | *(removed — X11 not available on ARM64 without XQuartz)* |
| C standard | *(implicit)* | `-std=c11` |
| Suppressed warnings | *(none)* | `-Wno-deprecated-register`, `-Wno-macro-redefined`, `-Wno-implicit-function-declaration`, `-Wno-comment` |

**Critical:** `drawtree.c` is `#include`-d textually inside `neighbor.c` (line 12) and must **not** be passed as a separate compilation unit — doing so causes duplicate symbol errors at link time.

### `library/neighbor/neighbor.c` — line 11

Removed a stray semicolon after an `#include` directive:

```c
// Before
#include "draw.h";

// After
#include "draw.h"
```

---

## Known limitations

- `Structure.app` is not signed or notarised.
- `make engine` and Neighbor's Makefile target `arm64-apple-macos13` with clang. On other platforms, build the engine from the official sources with your own compiler and put it in `bin/structure` or on the `PATH`.
- Curve fitting in JAS plots is not supported (it relies on `Thread.stop()`, which no longer works on recent JDKs). STRUCTURE does not expose it.
