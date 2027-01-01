#!/usr/bin/env bash
# The emojis, every look, one's own looks, the shutdown countdown and widgets in panels at the edges, in the
# running shell. The rest of the shell is in shell_start_test.sh, which explains the variables.
SHELL_START_PART=looks exec bash "$(dirname "${BASH_SOURCE[0]}")/shell_start_test.sh"
