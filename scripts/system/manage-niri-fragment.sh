#!/bin/sh
set -eu
exec "${CLAVIS_NIRI_CONFIG:-clavis-niri-config}" --fragment "$@"
