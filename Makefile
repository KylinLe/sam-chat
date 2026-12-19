SHELL := /bin/bash

SDK ?= $(shell ./scripts/resolve-sdk.sh)
CACHE_ENV := TMPDIR="$(CURDIR)/.cache/tmp" CLANG_MODULE_CACHE_PATH="$(CURDIR)/.cache/clang-module-cache"
SWIFT_FLAGS := --scratch-path .build --cache-path .cache/swiftpm/cache --config-path .cache/swiftpm/config --security-path .cache/swiftpm/security --disable-sandbox --sdk "$(SDK)"

.PHONY: build test app dmg run clean

build:
	mkdir -p .cache/tmp .cache/clang-module-cache
	$(CACHE_ENV) swift build $(SWIFT_FLAGS) --product SAMChat

test:
	mkdir -p .cache/tmp .cache/clang-module-cache
	$(CACHE_ENV) swift test $(SWIFT_FLAGS)

app:
	./scripts/build-app.sh release

dmg: app
	./scripts/build-dmg.sh

run: app
	open "dist/SAM Chat.app"

clean:
	rm -rf .build .build-sdk26 dist
