#!/usr/bin/env bash
set -euo pipefail

APP="$(basename "$PWD")"

case "${1:-dev}" in
    dev)
        v -o "$APP" .
        ;;

    release)
        docker run --rm \
            --user "$(id -u):$(id -g)" \
            -v "$PWD:/src:Z" \
            vbuilder:alpine3.24 \
            v -cc gcc -o "$APP.static" .
        ;;

    *)
        echo "Usage: $0 [dev|release]"
        exit 1
        ;;
esac