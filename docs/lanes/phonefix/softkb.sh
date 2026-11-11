#!/bin/bash
# Lane phonefix: reboot the shared simulator (headless, never raising the Simulator app) so tapping a text field
# brings up the iOS software keyboard. A hardware keyboard attaches at every boot; iOS hides the software keyboard
# while AutomaticMinimizationEnabled is on, and turns it back on after any hardware key event (`idb ui text`).
# So: never type with `idb ui text` in a keyboard run; type with softtype.py instead.
# `softkb.sh restore` puts the device's preferences back to what they were before this lane (both true).
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
value=false
if [ "${1:-}" = "restore" ]; then value=true; fi
xcrun simctl spawn "$SIM" defaults write com.apple.keyboard.preferences AutomaticMinimizationEnabled -bool "$value"
xcrun simctl spawn "$SIM" defaults write com.apple.keyboard.preferences HardwareKeyboardLastSeen -bool "$value"
xcrun simctl shutdown "$SIM"
xcrun simctl boot "$SIM"
xcrun simctl bootstatus "$SIM" > /dev/null
plutil -p "/Users/hatim/Library/Developer/CoreSimulator/Devices/$SIM/data/Library/Preferences/com.apple.keyboard.preferences.plist" | grep -e Hardware -e Minimiz
