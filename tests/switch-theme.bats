#!/usr/bin/env bats

load helpers

setup() {
    make_test_root
}

teardown() {
    clean_test_root
}

@test "tema válido ativa current" {
    make_mock_binaries

    run env \
        MOCK_PIDS=1234 \
        MOCK_LOG="$TEST_ROOT/kitten.log" \
        THEMES_ROOT="$TEST_ROOT/themes" \
        XDG_RUNTIME_DIR="$TEST_ROOT" \
        PATH="$TEST_ROOT/bin:$PATH" \
        "$TEST_ROOT/scripts/switch-theme.sh" tokyo-night

    assert_status 0
    assert_current tokyo-night
}

@test "tema inexistente falha" {
    run env \
        THEMES_ROOT="$TEST_ROOT/themes" \
        XDG_RUNTIME_DIR="$TEST_ROOT" \
        "$TEST_ROOT/scripts/switch-theme.sh" inexistente

    assert_status 1
}

@test "nome inválido falha" {
    run env \
        THEMES_ROOT="$TEST_ROOT/themes" \
        XDG_RUNTIME_DIR="$TEST_ROOT" \
        "$TEST_ROOT/scripts/switch-theme.sh" 'tema/ruim'

    assert_status 1
}

@test "módulo ausente falha" {
    rm "$TEST_ROOT/scripts/modules/kitty"

    run env \
        THEMES_ROOT="$TEST_ROOT/themes" \
        XDG_RUNTIME_DIR="$TEST_ROOT" \
        "$TEST_ROOT/scripts/switch-theme.sh" tokyo-night

    assert_status 1
}

@test "módulo symlink falha" {
    rm "$TEST_ROOT/scripts/modules/kitty"
    ln -s /bin/true "$TEST_ROOT/scripts/modules/kitty"

    run env \
        THEMES_ROOT="$TEST_ROOT/themes" \
        XDG_RUNTIME_DIR="$TEST_ROOT" \
        "$TEST_ROOT/scripts/switch-theme.sh" tokyo-night

    assert_status 1
}

@test "lock ocupado impede troca" {
    make_mock_binaries

    (
        exec 9>"$TEST_ROOT/theme-switch.lock"
        flock -n 9
        sleep 0.5
    ) &
    locker=$!

    sleep 0.05

    run env \
        THEMES_ROOT="$TEST_ROOT/themes" \
        XDG_RUNTIME_DIR="$TEST_ROOT" \
        "$TEST_ROOT/scripts/switch-theme.sh" tokyo-night

    wait "$locker" || true
    assert_status 1
}

@test "falha de módulo restaura current" {
    cat > "$TEST_ROOT/scripts/modules/kitty" <<'EOF'
#!/bin/sh
set -eu
action=${1:-}
if [ "$action" = validate ]; then exit 0; fi
if [ "$action" = apply ]; then exit 1; fi
if [ "$action" = rollback ]; then
    touch "${MOCK_ROLLBACK_MARKER:?}"
    exit 0
fi
exit 2
EOF
    chmod +x "$TEST_ROOT/scripts/modules/kitty"

    run env \
        MOCK_ROLLBACK_MARKER="$TEST_ROOT/rollback.called" \
        THEMES_ROOT="$TEST_ROOT/themes" \
        XDG_RUNTIME_DIR="$TEST_ROOT" \
        "$TEST_ROOT/scripts/switch-theme.sh" catppuccin-mocha

    assert_status 1
    assert_current tokyo-night
    [ -f "$TEST_ROOT/rollback.called" ]
}
