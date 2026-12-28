#!/usr/bin/env bash
# What notifications do in common situations, and which links may open.
exec node "$(dirname "${BASH_SOURCE[0]}")/notif_rules_test.js"
