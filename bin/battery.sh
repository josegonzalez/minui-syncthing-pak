#!/bin/sh
# shellcheck shell=sh
#
# Whether the battery is too low for Syncthing to keep writing to the card.

# Overridable for the test suite.
POWER_SUPPLY_PATH="${POWER_SUPPLY_PATH:-/sys/class/power_supply}"

# NextUI warns below 10%, and does not turn the device off when it runs flat.
BATTERY_PAUSE_AT="${BATTERY_PAUSE_AT:-10}"
# Higher than the pause level, so a wavering reading does not flip it on and off.
BATTERY_RESUME_AT="${BATTERY_RESUME_AT:-15}"

# Prints "<percent> <status>", or nothing on devices that do not report it here.
battery_read() {
    for supply in "$POWER_SUPPLY_PATH"/*; do
        [ -f "$supply/capacity" ] && [ -f "$supply/status" ] || continue
        echo "$(cat "$supply/capacity") $(cat "$supply/status")"
        return 0
    done
}

battery_is_low() {
    reading="$(battery_read)"
    [ "${reading#* }" = "Discharging" ] || return 1
    [ "${reading%% *}" -le "$BATTERY_PAUSE_AT" ] 2>/dev/null
}

battery_is_ok_again() {
    reading="$(battery_read)"
    case "${reading#* }" in
        Charging | Full) return 0 ;;
    esac
    [ "${reading%% *}" -ge "$BATTERY_RESUME_AT" ] 2>/dev/null
}
