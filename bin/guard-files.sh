#!/bin/sh
# shellcheck shell=sh
#
# How service-on, service-off and launch.sh keep track of bin/service-guard.

GUARD_PID_FILE="${GUARD_PID_FILE:-/tmp/syncthing-guard.pid}"
# Exists while the guard has stopped Syncthing because the battery is low.
GUARD_PAUSED_FILE="${GUARD_PAUSED_FILE:-/tmp/syncthing-guard.paused}"

# Stops the guard named in the pid file. After a crash the number may belong to
# another program by now, so check before killing it.
guard_stop() {
    if [ -f "$GUARD_PID_FILE" ]; then
        guard_pid="$(cat "$GUARD_PID_FILE")"
        if grep -q service-guard "/proc/$guard_pid/cmdline" 2>/dev/null; then
            kill "$guard_pid"
        fi
        rm -f "$GUARD_PID_FILE"
    fi
}
