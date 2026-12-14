.PHONY: build app run test core clean

export MACOSX_DEPLOYMENT_TARGET = 14.0

build: app

app:
	./scripts/build-app.sh

run: build
	open dist/Sharaza.app

test: core
	cargo test --workspace
	swift test --package-path macos

core:
	cargo build --release -p sharaza-ffi

clean:
	rm -rf dist/Sharaza.app target macos/.build
