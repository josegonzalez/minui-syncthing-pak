#!/usr/bin/env bats

load test_helper

setup() {
    export SYNCTHING_INDEX="$BATS_TEST_TMPDIR/index-v2"
    mkdir -p "$SYNCTHING_INDEX"
    # shellcheck source=bin/index-check.sh
    . "$REPO_ROOT/bin/index-check.sh"
}

# A file with a 4096-byte page size, a header that promises 300 pages, and $2
# pages of content.
make_db() {
    {
        printf 'SQLite format 3\000\020\000\000\000\000\000\000\000\000\000'
        printf '\000\000\000\000\000\001\054'
        head -c $(($2 * 4096 - 32)) /dev/zero
    } >"$SYNCTHING_INDEX/$1"
    # The page count is at offset 28.
    printf '\000\000\001\054' | dd of="$SYNCTHING_INDEX/$1" bs=1 seek=28 conv=notrunc 2>/dev/null
}

@test "the header is read as SQLite writes it" {
    make_db main.db 300
    [ "$(index_read_number "$SYNCTHING_INDEX/main.db" 16 2)" = 4096 ]
    [ "$(index_read_number "$SYNCTHING_INDEX/main.db" 28 4)" = 300 ]
}

@test "a complete index is left alone" {
    make_db main.db 300
    run index_is_short
    [ "$status" -ne 0 ]
}

@test "a file missing its end is damage" {
    make_db main.db 300
    make_db folder.0001-abc.db 50
    run index_is_short
    [ "$status" -eq 0 ]
    [[ "$output" == *folder.0001-abc.db ]]
}

# Killed during a checkpoint: SQLite finishes the job from the -wal file.
@test "missing pages that can still be in the wal file are not damage" {
    make_db main.db 290
    head -c $((20 * 4096)) /dev/zero >"$SYNCTHING_INDEX/main.db-wal"
    run index_is_short
    [ "$status" -ne 0 ]
}

@test "an empty file, a garbled one and no index at all are not called short" {
    : >"$SYNCTHING_INDEX/main.db"
    head -c 8192 /dev/zero >"$SYNCTHING_INDEX/folder.db"
    run index_is_short
    [ "$status" -ne 0 ]
    rm -rf "$SYNCTHING_INDEX"
    run index_is_short
    [ "$status" -ne 0 ]
}

@test "damage is recognised in the log, other errors are not" {
    log="$BATS_TEST_TMPDIR/log"
    echo 'WRN Error on folder (error="database disk image is malformed" folder.id=roms)' >"$log"
    index_reported_damaged "$log"
    # The h700 error. A new index would fail in the same way.
    echo 'WRN Error on folder (error="disk I/O error: input/output error")' >"$log"
    run index_reported_damaged "$log"
    [ "$status" -ne 0 ]
}

@test "setting the index aside keeps only the latest one" {
    mkdir "$SYNCTHING_INDEX.damaged"
    touch "$SYNCTHING_INDEX.damaged/old" "$SYNCTHING_INDEX/new"
    index_set_aside
    [ ! -e "$SYNCTHING_INDEX" ]
    [ -e "$SYNCTHING_INDEX.damaged/new" ]
    [ ! -e "$SYNCTHING_INDEX.damaged/old" ]
}
