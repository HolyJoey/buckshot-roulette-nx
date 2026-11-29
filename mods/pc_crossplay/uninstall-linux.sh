#!/bin/bash
# Removes the Buckshot Roulette NX crossplay mod (see install-linux.sh).
exec "$(dirname "${BASH_SOURCE[0]}")/install-linux.sh" --uninstall "$@"
