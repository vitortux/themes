#!/usr/bin/env bash

make_test_root() {
    TEST_ROOT=$(mktemp -d)
    mkdir -p \
        "$TEST_ROOT/themes/tokyo-night/kitty" \
        "$TEST_ROOT/themes/catppuccin-mocha/kitty" \
        "$TEST_ROOT/scripts/modules" \
        "$TEST_ROOT/bin"

    PROJECT_ROOT=$(CDPATH= cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)

    cp "$PROJECT_ROOT/scripts/switch-theme.sh" "$TEST_ROOT/scripts/switch-theme.sh"
    cp "$PROJECT_ROOT/scripts/modules/kitty_module" "$TEST_ROOT/scripts/modules/kitty_module"
    cp "$PROJECT_ROOT/scripts/modules/waybar_module" "$TEST_ROOT/scripts/modules/waybar_module"
    chmod +x "$TEST_ROOT/scripts/switch-theme.sh" "$TEST_ROOT/scripts/modules/kitty_module" "$TEST_ROOT/scripts/modules/waybar_module"

    printf 'background #1a1b26\n' > "$TEST_ROOT/themes/tokyo-night/kitty/current-theme.conf"
    printf 'background #1e1e2e\n' > "$TEST_ROOT/themes/catppuccin-mocha/kitty/current-theme.conf"
    ln -sfnT tokyo-night "$TEST_ROOT/themes/current"
}

clean_test_root() {
    rm -rf "${TEST_ROOT:-}"
}

make_mock_binaries() {
    cat > "$TEST_ROOT/bin/pgrep" <<'EOF'
#!/bin/sh
if [ -n "${MOCK_DISCOVERY_ROOT:-}" ]; then
    for pid in $(command -p pgrep -u "$(id -u)" -x kitty || :); do
        if grep -Fq "$MOCK_DISCOVERY_ROOT/scripts/modules/" "/proc/$pid/cmdline" 2>/dev/null; then
            printf '%s\n' "$pid"
        fi
    done
fi
[ -n "${MOCK_PIDS:-}" ] && printf '%s\n' "${MOCK_PIDS}" | tr ' ' '\n'
EOF

    cat > "$TEST_ROOT/bin/kitten" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "${MOCK_LOG:?}"

if [ "${MOCK_FAIL_OTHER:-0}" -eq 1 ]; then
    case "$*" in
        *kitty-1234*) ;;
        *) exit 1 ;;
    esac
fi

case "$*" in
    *kitty-1234*) [ "${MOCK_FAIL_1234:-0}" -eq 1 ] && exit 1 ;;
    *kitty-5678*) [ "${MOCK_FAIL_5678:-0}" -eq 1 ] && exit 1 ;;
esac

exit 0
EOF

    cat > "$TEST_ROOT/bin/pkill" <<'EOF'
#!/bin/sh
[ -n "${MOCK_SIGNAL_LOG:-}" ] && printf '%s\n' "$*" >> "$MOCK_SIGNAL_LOG"
[ "${MOCK_PKILL_FAIL:-0}" -eq 1 ] && exit 1
exit 0
EOF

    chmod +x "$TEST_ROOT/bin/pgrep" "$TEST_ROOT/bin/kitten" "$TEST_ROOT/bin/pkill"
}

assert_status() {
    [ "$status" -eq "$1" ]
}

assert_current() {
    [ "$(readlink "$TEST_ROOT/themes/current")" = "$1" ]
}
