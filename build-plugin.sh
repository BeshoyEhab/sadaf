#!/usr/bin/env bash
# Compat stub: the plugin build lives in install.sh. This script used to copy
# the libraries itself, next to the plugin loaders, where they shadowed the
# ones install.sh puts in Caelestia/lib.
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/install.sh" --build "$@"
