export DISPLAY_VERSION := $(shell python3 scripts/release/identity.py)
BASE := $(shell python3 scripts/release/identity.py base)
FRAMEWORKS = build/Sparkle/Sparkle.xcframework/macos-arm64_x86_64
ifeq ($(DISPLAY_VERSION),)
$(error Invalid release version)
endif
export MACOSX_DEPLOYMENT_TARGET = 14.0
APP = build/Display Studio.app
BIN = $(APP)/Contents/MacOS/DisplayStudio
SWIFT = swiftc -module-cache-path build/cache -target arm64-apple-macos14.0 -import-objc-header macos/Bridge.h -Ltarget/release -lmsi_monitor -framework IOKit -framework CoreFoundation -framework Security

.PHONY: all rust-release cli macos-app dmg linux-app linux-deb test smoke render-test

all: dmg

rust-release:
	cargo build --release --locked

cli: rust-release
	mkdir -p build
	cp target/release/msi-monitor build/display-studio
	ln -sf display-studio build/msi-monitor

# macOS
build/Sparkle/Sparkle.xcframework:
	mkdir -p build/Sparkle
	curl -fsSL --retry 3 https://github.com/sparkle-project/Sparkle/releases/download/2.10.0/Sparkle-for-Swift-Package-Manager.zip -o build/sparkle.zip
	echo "17e28312b8e18ab7cdbbe09a6fb28cc55a5479ec6c371dbc07cdecd2a14fd959  build/sparkle.zip" | shasum -a 256 -c -
	ditto -xk build/sparkle.zip build/Sparkle

M1DDC = vendor/m1ddc
build/m1ddc: $(wildcard $(M1DDC)/sources/*.m $(M1DDC)/headers/*.h) Makefile
	mkdir -p build/cache
	xcrun clang -target arm64-apple-macos14.0 -O2 -fmodules -fmodules-cache-path=build/cache -I$(M1DDC)/headers $(M1DDC)/sources/*.m -framework CoreDisplay -o $@

macos-app: build/Sparkle/Sparkle.xcframework rust-release build/m1ddc
	mkdir -p "$(APP)/Contents/MacOS"
	$(SWIFT) -F$(FRAMEWORKS) -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks -O macos/*.swift -o "$(BIN)"
	mkdir -p "$(APP)/Contents/Resources"
	swift -module-cache-path build/cache tools/Icon.swift
	iconutil -c icns build/Display.iconset -o "$(APP)/Contents/Resources/Display.icns"
	python3 scripts/release/identity.py --plist
	mkdir -p "$(APP)/Contents/Frameworks"
	ditto $(FRAMEWORKS)/Sparkle.framework "$(APP)/Contents/Frameworks/Sparkle.framework"
	cp -R macos/*.lproj "$(APP)/Contents/Resources/"
	cp build/Sparkle/LICENSE "$(APP)/Contents/Resources/Sparkle-LICENSE"
	mkdir -p "$(APP)/Contents/Helpers"
	install -m 755 build/m1ddc "$(APP)/Contents/Helpers/m1ddc"
	cp $(M1DDC)/LICENSE "$(APP)/Contents/Resources/m1ddc-LICENSE"
	codesign --force --sign - "$(APP)/Contents/Helpers/m1ddc"
	codesign --force --sign - "$(APP)"
	codesign --verify --deep --strict "$(APP)"

dmg: macos-app
	hdiutil create -ov -format UDZO -volname "Display Studio" -srcfolder "$(APP)" "build/$(BASE)-arm64.dmg"

# Linux
linux-app:
	cmake -S linux -B build/linux -DCMAKE_BUILD_TYPE=Release -DCORE_DIR="$(CURDIR)/target"
	cmake --build build/linux --parallel 2
	ctest --test-dir build/linux --output-on-failure

linux-deb: linux-app
	cd build/linux && cpack -G DEB
	mkdir -p release
	cp "build/linux/$(BASE)-linux-$$(dpkg --print-architecture).deb" release/

# Tests
test:
	cargo test --locked
	cargo clippy --all-targets --locked -- -D warnings

smoke: rust-release
	mkdir -p build
	$(SWIFT) -D PREVIEW_TEST macos/Localization.swift macos/Model.swift macos/Crosshair.swift tests/Smoke.swift -o build/smoke
	build/smoke

render-test: rust-release
	mkdir -p build
	$(SWIFT) -D PREVIEW_TEST macos/*.swift tests/Render.swift -o build/render-test
	build/render-test
