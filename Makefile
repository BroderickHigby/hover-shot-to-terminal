.PHONY: build test install uninstall package verify

build:
	./script/build_app.sh --release --universal

test:
	swift test

install:
	./script/install.sh

uninstall:
	./script/uninstall.sh

package:
	./script/package.sh

verify:
	./script/build_and_run.sh --verify
