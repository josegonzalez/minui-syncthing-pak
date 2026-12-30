#!/bin/sh
# shellcheck shell=sh
#
# Spotting a damaged Syncthing 2.x index, and moving it out of the way.
#
# The index is a set of SQLite files on an exFAT or FAT32 card. Neither has a
# journal, so when the battery runs flat during a write the files can come back
# shorter than they were. Syncthing does not repair that: the folder fails with
# "database disk image is malformed" and is retried forever. The index holds
# nothing that cannot be rebuilt by scanning the folders again, so a damaged one
# is set aside and Syncthing builds a new one.
#
# Syncthing 1.x is not covered: it recovers its LevelDB index by itself.

# Overridable so the test suite can point it at a temporary directory.
SYNCTHING_INDEX="${SYNCTHING_INDEX:-$USERDATA_PATH/Syncthing/config/index-v2}"

# The number stored big-endian in $3 bytes at offset $2 of file $1.
index_read_number() {
    number=0
    for byte in $(od -An -v -tu1 -j "$2" -N "$3" "$1" 2>/dev/null); do
        number=$((number * 256 + byte))
    done
    echo "$number"
}

index_file_size() {
    if [ -f "$1" ]; then
        wc -c <"$1"
    else
        echo 0
    fi
}

# True when the database file $1 is certainly missing pages. Its header says how
# many there should be. Pages can legitimately still be waiting in the -wal
# file, so only a gap larger than that file could fill counts as damage.
index_file_is_short() {
    size="$(index_file_size "$1")"
    # An empty file is a database that has not been written to yet.
    [ "$size" -gt 0 ] || return 1

    page_size="$(index_read_number "$1" 16 2)"
    # SQLite stores 65536, which does not fit in two bytes, as 1.
    [ "$page_size" -ne 1 ] || page_size=65536
    # The header could not be read. Leave the verdict to Syncthing.
    [ "$page_size" -ge 512 ] || return 1
    pages="$(index_read_number "$1" 28 4)"

    # In pages rather than bytes: a 32-bit shell overflows at 2 GiB.
    present=$(((size + $(index_file_size "$1-wal")) / page_size))
    [ "$present" -lt "$pages" ]
}

# True when any file of the index is cut short. Must run while Syncthing is
# stopped, as the files change under it otherwise.
index_is_short() {
    for file in "$SYNCTHING_INDEX"/*.db; do
        [ -f "$file" ] || continue
        if index_file_is_short "$file"; then
            echo "Cut short: $file"
            return 0
        fi
    done
    return 1
}

# True when Syncthing has reported a damaged index in its log $1.
index_reported_damaged() {
    grep -qE 'database disk image is malformed|file is not a database' "$1" 2>/dev/null
}

# Keeps the latest damaged index, in case somebody wants to look at it.
index_set_aside() {
    [ -d "$SYNCTHING_INDEX" ] || return 1
    rm -rf "$SYNCTHING_INDEX.damaged"
    mv "$SYNCTHING_INDEX" "$SYNCTHING_INDEX.damaged" || return 1
    sync
}
