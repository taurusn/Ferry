# Ferry build commands. See docs/BUILD.md.
SIM ?= 0D2AF19A-F817-4291-A412-58FBC04C1EA7
# Hatim's iPhone 15 Pro "Eight", by hardware ID: its name carries a trailing space, so matching by name fails.
DEVICE ?= 00008130-000E719C2E3A001C
DD = build/DerivedData
XB = xcodebuild -project Ferry.xcodeproj -derivedDataPath $(DD) -allowProvisioningUpdates
HOST_APP = $(DD)/Build/Products/Debug/Ferry Host.app

.PHONY: gen test build host host-app probe sim preview device device-log clean

gen:
	xcodegen generate

test:
	cd FerryKit && swift test

build: gen
	$(XB) -scheme FerryHost -configuration Debug -destination 'platform=macOS' build
	$(XB) -scheme Ferry -configuration Debug -destination 'platform=iOS Simulator,id=$(SIM)' build

# Ferry Host from the shell, with test hooks (inherits this terminal's privacy grants; see BUILD.md).
host: gen
	$(XB) -scheme FerryHost -configuration Debug -destination 'platform=macOS' build
	-pkill -f "Ferry Host.app/Contents/MacOS/Ferry Host"
	@for i in $$(seq 50); do pgrep -f "[F]erry Host.app/Contents/MacOS/Ferry Host" > /dev/null || break; sleep 0.1; done
	@if pgrep -f "[F]erry Host.app/Contents/MacOS/Ferry Host" > /dev/null; then pkill -9 -f "[F]erry Host.app/Contents/MacOS/Ferry Host"; for i in $$(seq 20); do pgrep -f "[F]erry Host.app/Contents/MacOS/Ferry Host" > /dev/null || break; sleep 0.1; done; if pgrep -f "[F]erry Host.app/Contents/MacOS/Ferry Host" > /dev/null; then echo "Ferry Host did not quit" >&2; exit 1; fi; fi
	FERRY_TEST_HOOKS=1 "$(HOST_APP)/Contents/MacOS/Ferry Host" > build/logs/host-stdout.log 2>&1 &

# Ferry Host as a real app in /Applications, for daily use and milestone exit runs.
host-app: gen
	$(XB) -scheme FerryHost -configuration Debug -destination 'platform=macOS' build
	-pkill -f "Ferry Host.app/Contents/MacOS/Ferry Host"
	@for i in $$(seq 50); do pgrep -f "[F]erry Host.app/Contents/MacOS/Ferry Host" > /dev/null || break; sleep 0.1; done
	@if pgrep -f "[F]erry Host.app/Contents/MacOS/Ferry Host" > /dev/null; then pkill -9 -f "[F]erry Host.app/Contents/MacOS/Ferry Host"; for i in $$(seq 20); do pgrep -f "[F]erry Host.app/Contents/MacOS/Ferry Host" > /dev/null || break; sleep 0.1; done; if pgrep -f "[F]erry Host.app/Contents/MacOS/Ferry Host" > /dev/null; then echo "Ferry Host did not quit" >&2; exit 1; fi; fi
	rm -rf "/Applications/Ferry Host.app" && cp -R "$(HOST_APP)" "/Applications/Ferry Host.app"
	open "/Applications/Ferry Host.app"

probe:
	bash FerryProbe/build.sh && bash FerryProbe/run.sh

sim: gen
	$(XB) -scheme Ferry -configuration Debug -destination 'platform=iOS Simulator,id=$(SIM)' build
	xcrun simctl boot $(SIM) 2>/dev/null || true
	xcrun simctl install $(SIM) "$(DD)/Build/Products/Debug-iphonesimulator/Ferry.app"
	xcrun simctl launch --terminate-running-process $(SIM) com.hatim.ferry

# Interactive iOS 26 preview. The debug fixture never selects a paired Mac.
preview: gen
	$(XB) -scheme Ferry -configuration Debug -destination 'platform=iOS Simulator,id=$(SIM)' -disableAutomaticPackageResolution COMPILER_INDEX_STORE_ENABLE=NO SWIFT_EMIT_LOC_STRINGS=NO GCC_GENERATE_DEBUGGING_SYMBOLS=NO ONLY_ACTIVE_ARCH=YES build
	xcrun simctl bootstatus $(SIM) -b
	xcrun simctl install $(SIM) "$(DD)/Build/Products/Debug-iphonesimulator/Ferry.app"
	SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo SIMCTL_CHILD_FERRY_NATIVE_PREVIEW=1 SIMCTL_CHILD_FERRY_CODE_SAY=tracked SIMCTL_CHILD_FERRY_CODE_MODE=pad xcrun simctl launch --terminate-running-process $(SIM) com.hatim.ferry
	open -a Simulator --args -CurrentDeviceUDID $(SIM)

# The iPhone over the cable (paid team: the install lasts a year).
device: gen
	$(XB) -scheme Ferry -configuration Debug -destination 'platform=iOS,id=$(DEVICE)' build
	xcrun devicectl device install app --device $(DEVICE) "$(DD)/Build/Products/Debug-iphoneos/Ferry.app"
	xcrun devicectl device process launch --device $(DEVICE) com.hatim.ferry

# The phone's connection journal (PRD CONN-13), copied off the iPhone over the cable.
device-log:
	xcrun devicectl device copy from --device $(DEVICE) --domain-type appDataContainer --domain-identifier com.hatim.ferry \
		--source "Library/Application Support/connection.log" --destination build/conn/device-connection.log
	@echo build/conn/device-connection.log

clean:
	rm -rf $(DD) build/loc
