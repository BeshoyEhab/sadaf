#!/usr/bin/env bash
# Popouts, windows, the clipboard history, arranging widgets, messages, the lock screen and every settings page, in
# the running shell. The rest of the shell is in shell_start_test.sh, which explains the variables.
SHELL_START_PART=windows exec bash "$(dirname "${BASH_SOURCE[0]}")/shell_start_test.sh"
