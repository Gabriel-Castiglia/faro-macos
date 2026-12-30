# Makefile
# Faro for macOS: how much of your Claude plan is left, on every computer you use.
#
# Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
# Date: December 14, 2026
# SPDX-License-Identifier: GPL-2.0-only

.PHONY: build check app probes guides clean

build:
	swift build

check:
	python3 tools/embed_probes.py --check
	swift run faro-selftest

app:
	sh tools/make_app.sh

probes:
	python3 tools/embed_probes.py

guides:
	python3 tools/make_guide.py

clean:
	rm -rf .build out
