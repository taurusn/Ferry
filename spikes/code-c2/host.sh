#!/bin/bash
# Starts the Debug Ferry Host with test hooks through C1's host.sh (which stops any running Ferry Host by PID first),
# with the extra arguments C2's test sessions get: only the test folder's local settings (Hatim's hooks stay out),
# and the skip acceptance for the resume case (his launch is skip).
export FERRY_TEST_CLAUDE_ARGS='["--setting-sources","local","--settings","{\"skipDangerousModePermissionPrompt\":true}"]'
exec /Users/hatim/Desktop/ferry/spikes/code-c1/host.sh
