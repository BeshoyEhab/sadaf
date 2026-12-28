#!/usr/bin/env bash
# Which apps do not disturb mutes, and that every one of them is heard again.
exec node "$(dirname "${BASH_SOURCE[0]}")/dnd_mute_test.js"
