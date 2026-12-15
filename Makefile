SHELL := /bin/bash
APP := build/Wattline.app
VERSION := $(shell plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
APP_DIR ?= $(HOME)/Applications
export MACOSX_DEPLOYMENT_TARGET := 14.0

.PHONY: all build test unit hardware integration run install uninstall package quality format clean ci version screenshots

all: build

build:
	./scripts/build.sh

version:
	@echo "$(VERSION)"

run: build
	open "$(APP)"

install: build
	./scripts/install.sh "$(APP)" "$(APP_DIR)"

uninstall:
	./scripts/uninstall.sh "$(APP_DIR)"

build/Meter.o: Sources/Sensors/Meter.c Sources/Sensors/Meter.h
	mkdir -p build
	xcrun clang -Wall -Wextra -Werror -c $< -o $@

unit: build/Meter.o
	xcrun swiftc -target arm64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) -warnings-as-errors -import-objc-header Sources/Sensors/Meter.h Sources/Sensors/Sensors.swift Tests/Unit/Tests.swift $< -o build/unit
	./build/unit

hardware: build/Meter.o
	xcrun swiftc -target arm64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) -import-objc-header Sources/Sensors/Meter.h Sources/Sensors/Sensors.swift Tests/Hardware/Hardware.swift $< -o build/hardware
	./build/hardware

integration: build
	./Tests/Integration/check.sh "$(APP)" "$(VERSION)"

test: unit integration

quality:
	xcrun swift-format lint --strict -r Sources Tests Resources
	xcrun clang --analyze -Xanalyzer -analyzer-output=text -Wall -Wextra -Werror Sources/Sensors/Meter.c
	plutil -lint Resources/Info.plist
	@for script in scripts/*.sh Tests/Integration/*.sh build.sh; do bash -n "$$script" || exit 1; done

format:
	xcrun swift-format format -i -r Sources Tests Resources

package: test
	./scripts/package.sh "$(APP)" "$(VERSION)"

ci: quality package

screenshots: build
	"$(APP)/Contents/MacOS/Wattline" --render docs/screenshots

clean:
	rm -rf build dist
