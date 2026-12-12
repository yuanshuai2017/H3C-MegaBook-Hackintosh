SDK := $(shell xcrun --show-sdk-path)
KEXT := build/LNLUSB4.kext
BIN  := $(KEXT)/Contents/MacOS/LNLUSB4

COMMON_FLAGS := \
	-arch x86_64 \
	-mmacosx-version-min=26.5 \
	-isysroot $(SDK) \
	-mkernel \
	-DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT \
	-fno-builtin -fno-common -fno-stack-protector \
	-Wall -Wextra -Wno-deprecated-declarations -Wno-inconsistent-missing-override -O2 \
	-I$(SDK)/System/Library/Frameworks/Kernel.framework/Headers \
	-I$(SDK)/System/Library/Frameworks/Kernel.framework/PrivateHeaders

CXXFLAGS := $(COMMON_FLAGS) -std=gnu++17 -fno-exceptions -fno-rtti -fapple-kext
CFLAGS   := $(COMMON_FLAGS) -std=gnu11

LDFLAGS := \
	-arch x86_64 \
	-mmacosx-version-min=26.5 \
	-isysroot $(SDK) \
	-Xlinker -kext \
	-nostdlib \
	-lkmodc++ -lkmod

.PHONY: all clean check

all: $(BIN)

build:
	mkdir -p build

build/LNLUSB4.o: LNLUSB4.cpp LNLUSB4.hpp USB4Regs.hpp TBReportNodes.hpp | build
	clang++ $(CXXFLAGS) -c LNLUSB4.cpp -o $@

build/TBReportNodes.o: TBReportNodes.cpp TBReportNodes.hpp | build
	clang++ $(CXXFLAGS) -c TBReportNodes.cpp -o $@

build/LNLUSB4_info.o: LNLUSB4_info.c | build
	clang $(CFLAGS) -c LNLUSB4_info.c -o $@

$(BIN): build/LNLUSB4.o build/TBReportNodes.o build/LNLUSB4_info.o Info.plist
	mkdir -p $(KEXT)/Contents/MacOS
	cp Info.plist $(KEXT)/Contents/Info.plist
	clang++ $(LDFLAGS) build/LNLUSB4.o build/TBReportNodes.o build/LNLUSB4_info.o -o $(BIN)
	@echo "Built $(KEXT) successfully."

check: $(BIN)
	plutil -lint $(KEXT)/Contents/Info.plist
	file $(BIN)
	nm -u $(BIN)

clean:
	rm -rf build
