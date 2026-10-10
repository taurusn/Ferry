# Ferry build commands. See docs/BUILD.md.
SIM ?= 0D2AF19A-F817-4291-A412-58FBC04C1EA7
# Hatim's iPhone 15 Pro "Eight", by hardware ID: its name carries a trailing space, so matching by name fails.
DEVICE ?= 00008130-000E719C2E3A001C
DD = build/DerivedData
XB = xcodebuild -project Ferry.xcodeproj -derivedDataPath $(DD) -allowProvisioningUpdates
HOST_APP = $(DD)/Build/Products/Debug/Ferry Host.app

.PHONY: gen test build host host-app probe sim device clean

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
	FERRY_TEST_HOOKS=1 "$(HOST_APP)/Contents/MacOS/Ferry Host" > build/logs/host-stdout.log 2>&1 &

# Ferry Host as a real app in /Applications, for daily use and milestone exit runs.
host-app: gen
	$(XB) -scheme FerryHost -configuration Debug -destination 'platform=macOS' build
	-pkill -f "Ferry Host.app/Contents/MacOS/Ferry Host"
	rm -rf "/Applications/Ferry Host.app" && cp -R "$(HOST_APP)" "/Applications/Ferry Host.app"
	open "/Applications/Ferry Host.app"

probe:
	bash FerryProbe/build.sh && bash FerryProbe/run.sh

sim: gen
	$(XB) -scheme Ferry -configuration Debug -destination 'platform=iOS Simulator,id=$(SIM)' build
	xcrun simctl boot $(SIM) 2>/dev/null || true
	xcrun simctl install $(SIM) "$(DD)/Build/Products/Debug-iphonesimulator/Ferry.app"
	xcrun simctl launch --terminate-running-process $(SIM) com.hatim.ferry

# The iPhone over the cable (free account: the install lasts 7 days).
device: gen
	$(XB) -scheme Ferry -configuration Debug -destination 'platform=iOS,id=$(DEVICE)' build
	xcrun devicectl device install app --device $(DEVICE) "$(DD)/Build/Products/Debug-iphoneos/Ferry.app"
	xcrun devicectl device process launch --device $(DEVICE) com.hatim.ferry

clean:
	rm -rf $(DD) build/loc
