#!/bin/bash
# Start the private VS Code used for filming. Its process id goes to code.pid.
cd "$(dirname "$0")"; media=$PWD; export lab=$(dirname "$media")
. ./setup.sh; cd "$dir/working"
echo $$ > "$media/code.pid"
exec "/Applications/Visual Studio Code.app/Contents/MacOS/Electron" --user-data-dir="$dir/profile" --extensions-dir="$dir/extensions" --disable-telemetry --skip-welcome --skip-release-notes --new-window --disable-gpu --remote-debugging-address=127.0.0.1 --remote-debugging-port=0 --disable-renderer-backgrounding --disable-background-timer-throttling --disable-backgrounding-occluded-windows ${1:+"$1"} >"$media/session.log" 2>&1
