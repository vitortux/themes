#!/usr/bin/env bats

load ../helpers

setup() {
    make_test_root
    make_mock_binaries
}

teardown() {
    clean_test_root
}

@test "validate aceita configuração presente" {
    run env \
        THEMES_ROOT="$TEST_ROOT/themes" \
        "$TEST_ROOT/scripts/modules/kitty_module" \
        validate "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

    assert_status 0
}

@test "validate rejeita configuração ausente" {
    rm "$TEST_ROOT/themes/tokyo-night/kitty/current-theme.conf"

    run env \
        THEMES_ROOT="$TEST_ROOT/themes" \
        "$TEST_ROOT/scripts/modules/kitty_module" \
        validate "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

    assert_status 1
}

@test "apply falha sem instância Kitty" {
    run env \
        MOCK_PIDS= \
        MOCK_LOG="$TEST_ROOT/kitten.log" \
        PATH="$TEST_ROOT/bin:$PATH" \
        THEMES_ROOT="$TEST_ROOT/themes" \
        "$TEST_ROOT/scripts/modules/kitty_module" \
        apply "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

    assert_status 1
}

@test "apply recarrega uma instância" {
    run env \
        MOCK_PIDS=1234 \
        MOCK_LOG="$TEST_ROOT/kitten.log" \
        PATH="$TEST_ROOT/bin:$PATH" \
        THEMES_ROOT="$TEST_ROOT/themes" \
        "$TEST_ROOT/scripts/modules/kitty_module" \
        apply "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

    assert_status 0
    grep -q 'tokyo-night/kitty/current-theme.conf' "$TEST_ROOT/kitten.log"
    [ "$(grep -c 'load-config' "$TEST_ROOT/kitten.log")" -eq 1 ]
}

@test "apply recarrega múltiplas instâncias" {
    run env \
        MOCK_PIDS='1234 5678' \
        MOCK_LOG="$TEST_ROOT/kitten.log" \
        PATH="$TEST_ROOT/bin:$PATH" \
        THEMES_ROOT="$TEST_ROOT/themes" \
        "$TEST_ROOT/scripts/modules/kitty_module" \
        apply "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

    assert_status 0
    [ "$(grep -c 'load-config' "$TEST_ROOT/kitten.log")" -eq 2 ]
}

@test "módulo não é descoberto como processo Kitty" {
    for action in apply rollback; do
        : > "$TEST_ROOT/kitten.log"
        run env \
            MOCK_PIDS=1234 \
            MOCK_DISCOVERY_ROOT="$TEST_ROOT" \
            MOCK_FAIL_OTHER=1 \
            MOCK_LOG="$TEST_ROOT/kitten.log" \
            PATH="$TEST_ROOT/bin:$PATH" \
            "$TEST_ROOT/scripts/modules/kitty_module" \
            "$action" "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

        assert_status 0
        [ "$(grep -c 'load-config' "$TEST_ROOT/kitten.log")" -eq 1 ]
        grep -q 'kitty-1234' "$TEST_ROOT/kitten.log"
    done

    cp "$TEST_ROOT/scripts/modules/kitty_module" "$TEST_ROOT/scripts/modules/kitty"
    run env \
        MOCK_PIDS=1234 \
        MOCK_DISCOVERY_ROOT="$TEST_ROOT" \
        MOCK_FAIL_OTHER=1 \
        MOCK_LOG="$TEST_ROOT/kitten.log" \
        PATH="$TEST_ROOT/bin:$PATH" \
        "$TEST_ROOT/scripts/modules/kitty" \
        apply "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"
    assert_status 1
}

@test "apply falha quando reload é parcial" {
    run env \
        MOCK_PIDS='1234 5678' \
        MOCK_FAIL_5678=1 \
        MOCK_LOG="$TEST_ROOT/kitten.log" \
        PATH="$TEST_ROOT/bin:$PATH" \
        THEMES_ROOT="$TEST_ROOT/themes" \
        "$TEST_ROOT/scripts/modules/kitty_module" \
        apply "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

    assert_status 1
}

@test "rollback recarrega arquivo anterior" {
    run env \
        MOCK_PIDS=1234 \
        MOCK_LOG="$TEST_ROOT/kitten.log" \
        PATH="$TEST_ROOT/bin:$PATH" \
        THEMES_ROOT="$TEST_ROOT/themes" \
        "$TEST_ROOT/scripts/modules/kitty_module" \
        rollback "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

    assert_status 0
    grep -q 'tokyo-night/kitty/current-theme.conf' "$TEST_ROOT/kitten.log"
    [ "$(grep -c 'load-config' "$TEST_ROOT/kitten.log")" -eq 1 ]
}
