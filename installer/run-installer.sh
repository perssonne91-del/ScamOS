#!/bin/sh
# ScamOS Flex - launch the system installer (Calamares).
# Runs from the live session; refuses to run on an installed system.
if [ "$(id -u)" -eq 0 ] || sudo -n true 2>/dev/null; then
    exec calamares -d
fi
exec pkexec calamares -d
