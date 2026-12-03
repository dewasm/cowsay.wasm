ifeq ($(strip $(WASI_SDK_PATH)),)
WASI_SDK_PATH := $(or $(shell mise where wasi-sdk 2>/dev/null),/opt/wasi-sdk)
endif

CFLAGS ?= -Wall -Wextra -std=c99
WASM_CFLAGS = $(CFLAGS) -Oz -flto -Wl,--strip-all

COWS = $(sort $(wildcard cows/*.cow))
SRC = cowsay.c width.c
WASM_SRC = $(SRC) alloc.c

# README promises a wasm binary under 100 kB; check-size holds every build to it.
WASM_SIZE_LIMIT = 100000

# The tables follow the version vendored in ucd/; update-ucd takes UNICODE_VERSION to move it.
UCD = ucd
UCD_FILES = $(UCD)/EastAsianWidth.txt $(UCD)/DerivedCoreProperties.txt \
            $(UCD)/DerivedGeneralCategory.txt $(UCD)/emoji-data.txt \
            $(UCD)/GraphemeBreakProperty.txt

.PHONY: all lint update-ucd clean
.PHONY: check check-width check-wasm check-debug check-native check-size check-docs check-third-party-cows

all: cowsay.wasm

cows_embedded.h: tools/embed-cows.pl $(COWS)
	perl tools/embed-cows.pl $(COWS) > $@

cowsay.wasm: $(WASM_SRC) cows_embedded.h unicode_tables.h width.h
	$(WASI_SDK_PATH)/bin/clang --target=wasm32-wasip1 $(WASM_CFLAGS) -o $@ $(WASM_SRC)
	@command -v wasm-opt >/dev/null && { wasm-opt -Oz -o $@.opt $@ && mv $@.opt $@; } || true
	@ls -l $@

# The same program with DWARF, for tools that map wasm code back to source lines.
# -O1 keeps the functions apart, and wasm-opt is kept out, since it drops DWARF.
cowsay-debug.wasm: $(WASM_SRC) cows_embedded.h unicode_tables.h width.h
	$(WASI_SDK_PATH)/bin/clang --target=wasm32-wasip1 $(CFLAGS) -g -O1 -fdebug-prefix-map=$(CURDIR)=. \
		--no-wasm-opt -o $@ $(WASM_SRC)
	@ls -l $@

cowsay-native: $(SRC) cows_embedded.h unicode_tables.h width.h
	$(CC) $(CFLAGS) -O2 -o $@ $(SRC)

width-test: test/width-test.c width.c unicode_tables.h width.h $(UCD)/GraphemeBreakTest.txt
	$(CC) $(CFLAGS) -O1 -I. -o $@ test/width-test.c width.c

check: check-width check-wasm check-native check-size check-docs

check-width: width-test
	@./width-test

check-wasm: cowsay.wasm
	@COWSAY_TEST_MODE=wasm bash test/run.sh

check-debug: cowsay-debug.wasm
	@COWSAY_TEST_MODE=wasm COWSAY_WASM=cowsay-debug.wasm bash test/run.sh

check-native: cowsay-native
	@bash test/run.sh

check-third-party-cows: $(if $(filter wasm,$(COWSAY_TEST_MODE)),cowsay.wasm,cowsay-native)
	@bash test/run.sh --third-party-cows

check-size: cowsay.wasm
	@size=$$(wc -c < cowsay.wasm | tr -d ' '); \
	if [ "$$size" -ge $(WASM_SIZE_LIMIT) ]; then \
	  echo "cowsay.wasm: $$size bytes, not under $(WASM_SIZE_LIMIT)" >&2; exit 1; \
	fi; \
	echo "cowsay.wasm: $$size bytes, under $(WASM_SIZE_LIMIT)"

check-docs:
	@bash test/check-docs.sh

docs/clawd.svg: cowsay-native tools/ansi-to-svg.pl cows/clawd.cow
	./cowsay-native -f clawd "Hello from cowsay.wasm" \
	  | perl tools/ansi-to-svg.pl '$$ cowsay -f clawd "Hello from cowsay.wasm"' > $@

unicode_tables.h: tools/gen-unicode-tables.pl $(UCD_FILES)
	perl tools/gen-unicode-tables.pl $(UCD) > $@

update-ucd:
	@if [ -z "$(UNICODE_VERSION)" ]; then \
	  current=$$(sed -n '1s/^# EastAsianWidth-\(.*\)\.txt$$/\1/p' $(UCD)/EastAsianWidth.txt); \
	  echo "update-ucd: UNICODE_VERSION is not set; $(UCD)/ holds Unicode $$current now." >&2; \
	  echo "Run: make update-ucd UNICODE_VERSION=<version>" >&2; \
	  exit 1; \
	fi
	sh tools/fetch-ucd.sh $(UNICODE_VERSION) $(UCD)

lint:
	shellcheck test/run.sh
	shellcheck test/check-docs.sh
	perl -c test/gen-fuzz.pl
	perl -c tools/ansi-to-svg.pl
	perl -c tools/embed-cows.pl
	perl -c tools/gen-unicode-tables.pl
	shellcheck tools/fetch-ucd.sh

clean:
	rm -f cowsay.wasm cowsay-native cowthink-native width-test cows_embedded.h unicode_tables.h
