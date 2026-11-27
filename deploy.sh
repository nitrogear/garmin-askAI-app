#!/bin/bash
# Build a sideload .prg for the real watch with the OpenAI key baked in.
# Sideloaded apps can't be configured from Garmin Connect, so the key
# goes into the build. The key is read from (first found):
#   $OPENAI_API_KEY
#   ~/garmin-keys/openai.key
# It is written only into a temp copy under bin/, never into the sources.
set -e
cd "$(dirname "$0")"

DEVICE="${1:-fenix9prosolar51mm}"
CIQ="$HOME/Library/Application Support/Garmin/ConnectIQ"
SDK="${SDK:-$(sed 's:/*$::' "$CIQ/current-sdk.cfg")}"
DEV_KEY="${KEY:-$HOME/garmin-keys/developer_key.der}"
KEY_FILE="$HOME/garmin-keys/openai.key"

API_KEY="${OPENAI_API_KEY:-}"
if [ -z "$API_KEY" ] && [ -f "$KEY_FILE" ]; then
    API_KEY="$(tr -d ' \r\n' < "$KEY_FILE")"
fi
if [ -z "$API_KEY" ]; then
    echo "No OpenAI key. Put it in $KEY_FILE (chmod 600) or set OPENAI_API_KEY." >&2
    exit 1
fi
if ! [[ "$API_KEY" =~ ^[A-Za-z0-9_-]+$ ]]; then
    echo "OpenAI key contains unexpected characters." >&2
    exit 1
fi

STAGE="bin/device-build"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -R manifest.xml monkey.jungle source resources resources-ukr "$STAGE/"
sed -i '' "s|<property id=\"openaiKey\" type=\"string\"></property>|<property id=\"openaiKey\" type=\"string\">$API_KEY</property>|" \
    "$STAGE/resources/settings/properties.xml"
grep -q "$API_KEY" "$STAGE/resources/settings/properties.xml" || { echo "Failed to inject key." >&2; exit 1; }

"$SDK/bin/monkeyc" -d "$DEVICE" -f "$STAGE/monkey.jungle" -o bin/AskAI-watch.prg -y "$DEV_KEY" -r -w
rm -rf "$STAGE"

echo
echo "Ready: $(pwd)/bin/AskAI-watch.prg"
echo "Copy it to the watch folder GARMIN/Apps/ (via OpenMTP)."
