#!/bin/bash
# Build and run Ask AI in the Connect IQ simulator (with app settings).
set -e
cd "$(dirname "$0")"

DEVICE="${1:-fenix9prosolar51mm}"
CIQ="$HOME/Library/Application Support/Garmin/ConnectIQ"
SDK="${SDK:-$(sed 's:/*$::' "$CIQ/current-sdk.cfg")}"
KEY="${KEY:-$HOME/garmin-keys/developer_key.der}"

mkdir -p bin
"$SDK/bin/monkeyc" -d "$DEVICE" -f monkey.jungle -o bin/askAI.prg -y "$KEY" -w

# Start the simulator (no-op if it's already open).
"$SDK/bin/connectiq"

# Push the app together with its settings file, so the simulator's
# "Edit Application Settings" knows about openaiKey etc.
# Retry while the simulator is still starting up.
for attempt in 1 2 3 4 5 6 7 8 9 10; do
    if "$SDK/bin/monkeydo" bin/askAI.prg "$DEVICE" \
        -a "bin/askAI-settings.json:GARMIN/Settings/ASKAI-settings.json" 2>&1 \
        | tee /dev/stderr | grep -q "Unable to connect to simulator"; then
        echo "Waiting for simulator... ($attempt)"
        sleep 2
    else
        exit 0
    fi
done
echo "Simulator did not start." >&2
exit 1
