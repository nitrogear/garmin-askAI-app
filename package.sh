#!/bin/bash
# Build the Connect IQ Store package (bin/AskAI.iq) from clean sources.
# Refuses to build if any secret (OpenAI key, GitHub token, private key)
# is found in the files that go into the package.
set -e
cd "$(dirname "$0")"

CIQ="$HOME/Library/Application Support/Garmin/ConnectIQ"
SDK="${SDK:-$(sed 's:/*$::' "$CIQ/current-sdk.cfg")}"
DEV_KEY="${KEY:-$HOME/garmin-keys/developer_key.der}"
OUT="bin/AskAI.iq"

# 1) The OpenAI key must be empty in the store build.
if ! grep -q '<property id="openaiKey" type="string"></property>' resources/settings/properties.xml; then
    echo "ERROR: openaiKey in resources/settings/properties.xml is not empty." >&2
    exit 1
fi

# 2) No secrets anywhere in sources/resources.
if grep -rnIE 'sk-[A-Za-z0-9_-]{16,}|sk-proj-|ghp_[A-Za-z0-9]{20,}|github_pat_|BEGIN (RSA |OPENSSH |EC )?PRIVATE KEY' \
        manifest.xml monkey.jungle source resources resources-*; then
    echo "ERROR: possible secret found above; not packaging." >&2
    exit 1
fi

VERSION=$(sed -n 's/^const APP_VERSION = "\(.*\)";/\1/p' source/AskView.mc)

mkdir -p bin
"$SDK/bin/monkeyc" -e -r -w -f monkey.jungle -o "$OUT" -y "$DEV_KEY"

# 3) Double-check the built package (.iq is a 7z archive; macOS tar can read it).
if ! tar -tf "$OUT" >/dev/null 2>&1; then
    echo "WARNING: could not open $OUT to verify its contents." >&2
elif tar -xOf "$OUT" | grep -aqE 'sk-[A-Za-z0-9_-]{16,}|sk-proj-'; then
    echo "ERROR: built package contains something that looks like an OpenAI key." >&2
    rm -f "$OUT"
    exit 1
fi

echo
echo "Ready: $(pwd)/$OUT  (app version $VERSION)"
echo "Upload at https://apps-developer.garmin.com as a Beta app. See STORE.md."
