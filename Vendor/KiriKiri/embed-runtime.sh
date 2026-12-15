#!/bin/sh
set -eu

source_app=${SCRIPT_INPUT_FILE_0:?}
embedded_app=${SCRIPT_OUTPUT_FILE_0:?}
staging_dir=$(/usr/bin/mktemp -d "${TARGET_TEMP_DIR:?}/krkr-helper.XXXXXX")
trap '/bin/rm -rf "$staging_dir"' EXIT
staged_app="$staging_dir/KiriKiriRuntime.app"

/usr/bin/ditto "$source_app" "$staged_app"
if LC_ALL=C /usr/bin/grep -aq '/Users/' "$staged_app/Contents/MacOS/krkrsdl3"; then
    echo "error: Rebuild the KiriKiri helper without local user paths." >&2
    exit 1
fi
if [ "${CODE_SIGNING_ALLOWED:-YES}" != NO ]; then
    identity=${EXPANDED_CODE_SIGN_IDENTITY:--}
    set -- --force --sign "$identity"
    if [ "${ENABLE_HARDENED_RUNTIME:-NO}" = YES ]; then
        set -- "$@" --options runtime
    fi
    /usr/bin/codesign "$@" "$staged_app"
fi

/bin/mkdir -p "$(/usr/bin/dirname "$embedded_app")"
/bin/rm -rf "$embedded_app"
/bin/mv "$staged_app" "$embedded_app"
