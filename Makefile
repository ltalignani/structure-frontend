# Structure Frontend build.
#
#   make          Frontend JAR (class/Structure.jar) and Neighbor
#   make engine   download the official STRUCTURE engine sources, check them,
#                 and compile bin/structure (clang, arm64-apple-macos13)
#   make app      self-contained build/Structure.app (needs a JDK 17+ at run time)
#   make run      start the Frontend from this directory
#   make verify   check that the native binaries are arm64
#   make clean    remove build products
#
# Requirements: a JDK 17 or later (javac, jar) and clang. No other dependency.

JAVA_HOME ?=
ifneq ($(JAVA_HOME),)
JAVA_BIN := $(JAVA_HOME)/bin/
endif
JAVAC := $(JAVA_BIN)javac
JAVA  := $(JAVA_BIN)java
JAR   := $(JAVA_BIN)jar
JFLAGS := --release 17 -encoding ISO-8859-1 -nowarn

BUILD      := build
JAS_OUT    := $(BUILD)/jas
FE_OUT     := $(BUILD)/classes
FRONTEND_JAR := class/Structure.jar

JAS_SOURCES := $(shell find third_party -name '*.java')
JAS_RESOURCES := third_party/jas-plotter/src/main/resources
FE_SOURCES  := $(shell find . -name '*.java' -not -path './third_party/*' -not -path './$(BUILD)/*')

NEIGHBOR := library/neighbor/neighbor

ENGINE_URL := https://web.stanford.edu/group/pritchardlab/structure_software/release_versions/v2.3.4/structure_kernel_source.tar.gz
ENGINE_MD5 := 4e0591678cdbfe79347d272b5dceeda1
ENGINE_TGZ := $(BUILD)/structure_kernel_source.tar.gz
ENGINE_SRC := $(BUILD)/structure_kernel_src
ENGINE     := bin/structure
ENGINE_CC  := clang -target arm64-apple-macos13 -std=gnu17

APP := $(BUILD)/Structure.app

.PHONY: all engine app run verify clean

all: $(FRONTEND_JAR) $(NEIGHBOR)

# --- Frontend ---------------------------------------------------------------

$(BUILD)/jas.stamp: $(JAS_SOURCES)
	@mkdir -p $(JAS_OUT)
	@echo "javac  third_party -> $(JAS_OUT)"
	@$(JAVAC) $(JFLAGS) -d $(JAS_OUT) $(JAS_SOURCES)
	cp -R $(JAS_RESOURCES)/. $(JAS_OUT)/
	@touch $@

$(BUILD)/classes.stamp: $(BUILD)/jas.stamp $(FE_SOURCES)
	@mkdir -p $(FE_OUT)
	@echo "javac  Frontend -> $(FE_OUT)"
	@$(JAVAC) $(JFLAGS) -cp $(JAS_OUT) -d $(FE_OUT) $(FE_SOURCES)
	@touch $@

$(FRONTEND_JAR): $(BUILD)/classes.stamp
	@mkdir -p $(dir $@)
	$(JAR) --create --file $@ --main-class RunStructure \
		-C $(FE_OUT) . -C $(JAS_OUT) .

# --- Neighbor (PHYLIP) ------------------------------------------------------

$(NEIGHBOR):
	$(MAKE) -C library/neighbor

# --- STRUCTURE engine (official sources, not versioned here) ---------------

engine: $(ENGINE)

$(ENGINE_TGZ):
	@mkdir -p $(BUILD)
	curl -fsSL -o $@.part $(ENGINE_URL)
	@sum=$$(md5 -q $@.part 2>/dev/null || md5sum $@.part | cut -d' ' -f1); \
	if [ "$$sum" != "$(ENGINE_MD5)" ]; then \
		echo "md5 mismatch for $(ENGINE_URL): $$sum" >&2; rm -f $@.part; exit 1; \
	fi
	mv $@.part $@

$(ENGINE): $(ENGINE_TGZ)
	tar -xzf $(ENGINE_TGZ) -C $(BUILD)
	$(MAKE) -C $(ENGINE_SRC) CC="$(ENGINE_CC)"
	@mkdir -p $(dir $@)
	cp $(ENGINE_SRC)/structure $@
	file $@

# --- macOS application ------------------------------------------------------

app: all engine
	@mkdir -p $(BUILD)
	rm -rf $(APP)
	cp -R packaging/Structure.app $(APP)
	@R=$(APP)/Contents/Resources; \
	mkdir -p $$R/class $$R/bin $$R/library/neighbor && \
	cp $(FRONTEND_JAR) $$R/class/ && \
	cp -R images $$R/ && \
	cp $(NEIGHBOR) library/neighbor/fontfile library/neighbor/font1 \
	   library/neighbor/NOTE library/neighbor/COPYRIGHT $$R/library/neighbor/ && \
	cp $(ENGINE) $$R/bin/ && \
	cp LICENSE NOTICE $$R/
	chmod +x $(APP)/Contents/MacOS/Structure
	@echo "Built $(APP)"

# --- Helpers ----------------------------------------------------------------

run: all
	$(JAVA) -jar $(FRONTEND_JAR)

verify:
	@for f in $(NEIGHBOR) $(ENGINE); do [ -f $$f ] && file $$f; done; true

clean:
	rm -rf $(BUILD) $(FRONTEND_JAR)
	$(MAKE) -C library/neighbor clean
