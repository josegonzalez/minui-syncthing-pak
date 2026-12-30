#!/usr/bin/env bats

load test_helper

setup() {
    export POWER_SUPPLY_PATH="$BATS_TEST_TMPDIR/power_supply"
    # The charger is listed too, without a capacity.
    mkdir -p "$POWER_SUPPLY_PATH/a-usb" "$POWER_SUPPLY_PATH/battery"
    # shellcheck source=bin/battery.sh
    . "$REPO_ROOT/bin/battery.sh"
}

battery() {
    echo "$1" >"$POWER_SUPPLY_PATH/battery/capacity"
    echo "$2" >"$POWER_SUPPLY_PATH/battery/status"
}

@test "10% and falling is low, 11% is not" {
    battery 10 Discharging
    battery_is_low
    battery 11 Discharging
    run battery_is_low
    [ "$status" -ne 0 ]
}

@test "a low battery that is charging is fine" {
    battery 3 Charging
    run battery_is_low
    [ "$status" -ne 0 ]
    battery_is_ok_again
}

@test "a reading that wavers does not start it again" {
    battery 12 Discharging
    run battery_is_ok_again
    [ "$status" -ne 0 ]
    battery 15 Discharging
    battery_is_ok_again
}

@test "a device that does not report its battery is never low" {
    run battery_is_low
    [ "$status" -ne 0 ]
}
