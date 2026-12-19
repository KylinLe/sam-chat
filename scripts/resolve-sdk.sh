#!/usr/bin/env bash
set -euo pipefail

if [[ -n "${SAMCHAT_SDK:-}" ]]; then
    printf '%s\n' "$SAMCHAT_SDK"
    exit 0
fi

CLT_SDKS="/Library/Developer/CommandLineTools/SDKs"
if [[ "$(xcode-select -p)" == "/Library/Developer/CommandLineTools" && -d "$CLT_SDKS/MacOSX26.5.sdk" && -d "$CLT_SDKS/MacOSX27.3.sdk" ]]; then
    # The installed 27.3 SDK uses SwiftUI macros whose plugin is not included
    # in Command Line Tools. The 26.5 SDK has the Liquid Glass API and works
    # with the available compiler. Set SAMCHAT_SDK to override this fallback.
    printf '%s\n' "$CLT_SDKS/MacOSX26.5.sdk"
    exit 0
fi

xcrun --sdk macosx --show-sdk-path
