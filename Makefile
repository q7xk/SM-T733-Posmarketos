PYTHON ?= python3
PMB := build/venv/bin/pmbootstrap
APORTS := build/pmaports
ZIP := build/out/pmos-samsung-gts7fewifi.zip

.PHONY: all check setup pmaports seed-distfiles build odin twrp verify clean

all: build odin twrp

check:
	@for f in scripts/*.sh; do sh -n "$$f" || exit 1; done
	@$(PYTHON) -m py_compile scripts/90-verify-sources.py
	@sh -n installer/twrp/update-binary
	@echo "syntax checks passed"

setup:
	scripts/10-setup-pmbootstrap.sh

pmaports:
	scripts/20-prepare-pmaports.sh

seed-distfiles:
	scripts/25-seed-distfiles.sh

build: setup pmaports
	scripts/30-build.sh

odin:
	scripts/40-make-odin-tar.sh

twrp:
	scripts/50-patch-recovery-zip.sh

verify:
	$(PYTHON) scripts/90-verify-sources.py

clean:
	rm -rf build
