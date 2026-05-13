BUILD_DIR := build
PATCHER := $(BUILD_DIR)/SolariumFallback.dylib
SRC := SolariumFallback.m
CLANGFLAGS := -dynamiclib -fobjc-arc -arch arm64 -arch x86_64 -mmacosx-version-min=15.0 -Wl,-install_name,@rpath/SolariumFallback.dylib -framework Cocoa

.PHONY: all build clean install uninstall plan test

all: build

build: $(PATCHER)

$(PATCHER): $(SRC)
	mkdir -p $(BUILD_DIR)
	xcrun clang $(CLANGFLAGS) $(SRC) -o $(PATCHER)
	codesign -s - --force $(PATCHER)

install:
	@test -n "$(APP)" || (echo "usage: make install APP=/Applications/App.app" >&2; exit 2)
	./patcher install "$(APP)"

uninstall:
	@test -n "$(APP)" || (echo "usage: make uninstall APP=/Applications/App.app" >&2; exit 2)
	./patcher uninstall "$(APP)"

plan:
	@test -n "$(APP)" || (echo "usage: make plan APP=/Applications/App.app" >&2; exit 2)
	./patcher plan "$(APP)"

test:
	./test.sh

clean:
	rm -rf $(BUILD_DIR)
