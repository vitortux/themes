#!/usr/bin/env bats

load ../helpers

setup() {
    make_test_root
    make_mock_binaries
    WAYBAR_HOME="$TEST_ROOT/waybar-home"
    RUNTIME_DIR="$TEST_ROOT/runtime"
    mkdir -p "$WAYBAR_HOME" "$RUNTIME_DIR"
    make_waybar_theme "$TEST_ROOT/themes/catppuccin-mocha"
    make_waybar_theme "$TEST_ROOT/themes/tokyo-night"
}

teardown() {
    clean_test_root
}

make_waybar_theme() {
    mkdir -p "$1/waybar"
    printf '{}\n' > "$1/waybar/config.jsonc"
    printf '/* style */\n' > "$1/waybar/style.css"
    printf '@define-color text #fff;\n' > "$1/waybar/palette.css"
}

run_waybar_module() {
    run env \
        WAYBAR_CONFIG_DIR="$WAYBAR_HOME" \
        XDG_RUNTIME_DIR="$RUNTIME_DIR" \
        PATH="$TEST_ROOT/bin:$PATH" \
        "$TEST_ROOT/scripts/modules/waybar_module" "$@"
}

@test "validate ignora tema sem Waybar" {
    run_waybar_module validate "$TEST_ROOT/themes/no-waybar" "$TEST_ROOT/themes"

    assert_status 1
}

@test "fallback ausente mantém os links existentes" {
    run_waybar_module apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"
    assert_status 0

    run_waybar_module validate "$TEST_ROOT/themes/no-waybar" "$TEST_ROOT/themes"
    assert_status 1
    [[ "$output" == *'mantendo configuração atual'* ]]
    [ "$(readlink "$WAYBAR_HOME/config.jsonc")" = "$TEST_ROOT/themes/catppuccin-mocha/waybar/config.jsonc" ]
    [ -L "$WAYBAR_HOME/style.css" ] && [ -L "$WAYBAR_HOME/palette.css" ]
}

@test "validate aceita a base quando tema não tem Waybar" {
    printf 'configuração base\n' > "$WAYBAR_HOME/config.jsonc.backup"
    run_waybar_module validate "$TEST_ROOT/themes/no-waybar" "$TEST_ROOT/themes"

    assert_status 0
}

@test "validate rejeita pasta Waybar incompleta" {
    mkdir -p "$TEST_ROOT/themes/no-waybar/waybar"
    printf '{}\n' > "$TEST_ROOT/themes/no-waybar/waybar/config.jsonc"

    run_waybar_module validate "$TEST_ROOT/themes/no-waybar" "$TEST_ROOT/themes"

    assert_status 2
}

@test "validate aceita os três arquivos do tema" {
    run_waybar_module validate "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"

    assert_status 0
}

@test "apply cria symlinks e sinaliza Waybar em execução" {
    run env \
        WAYBAR_CONFIG_DIR="$WAYBAR_HOME" \
        XDG_RUNTIME_DIR="$RUNTIME_DIR" \
        PATH="$TEST_ROOT/bin:$PATH" \
        MOCK_PIDS=1234 \
        MOCK_SIGNAL_LOG="$TEST_ROOT/signals.log" \
        "$TEST_ROOT/scripts/modules/waybar_module" \
        apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"

    assert_status 0
    [ "$(readlink "$WAYBAR_HOME/config.jsonc")" = "$TEST_ROOT/themes/catppuccin-mocha/waybar/config.jsonc" ]
    [ "$(readlink "$WAYBAR_HOME/style.css")" = "$TEST_ROOT/themes/catppuccin-mocha/waybar/style.css" ]
    [ "$(readlink "$WAYBAR_HOME/palette.css")" = "$TEST_ROOT/themes/catppuccin-mocha/waybar/palette.css" ]
    grep -q -- '-USR2' "$TEST_ROOT/signals.log"
}

@test "apply prepara symlinks sem Waybar em execução" {
    run env \
        WAYBAR_CONFIG_DIR="$WAYBAR_HOME" \
        XDG_RUNTIME_DIR="$RUNTIME_DIR" \
        PATH="$TEST_ROOT/bin:$PATH" \
        MOCK_PIDS= \
        "$TEST_ROOT/scripts/modules/waybar_module" \
        apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"

    assert_status 0
    [ -L "$WAYBAR_HOME/config.jsonc" ]
    [ ! -e "$TEST_ROOT/signals.log" ]
}

@test "apply não substitui arquivo real da home" {
    printf 'configuração original\n' > "$WAYBAR_HOME/config.jsonc"

    run_waybar_module apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"

    assert_status 1
    [ "$(cat "$WAYBAR_HOME/config.jsonc")" = 'configuração original' ]
    [ ! -L "$WAYBAR_HOME/style.css" ]
}

@test "apply não substitui symlink externo" {
    ln -s /tmp/outside.css "$WAYBAR_HOME/style.css"

    run_waybar_module apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"

    assert_status 1
    [ "$(readlink "$WAYBAR_HOME/style.css")" = /tmp/outside.css ]
}

@test "fallback usa backup e volta ao tema sem alterá-lo" {
    printf 'configuração base\n' > "$WAYBAR_HOME/config.jsonc.backup"
    run_waybar_module apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"
    assert_status 0

    run_waybar_module apply "$TEST_ROOT/themes/no-waybar" "$TEST_ROOT/themes"
    assert_status 0
    [ "$(readlink "$WAYBAR_HOME/config.jsonc")" = config.jsonc.backup ]
    [ "$(cat "$WAYBAR_HOME/config.jsonc")" = 'configuração base' ]
    [ ! -e "$WAYBAR_HOME/style.css" ] && [ ! -L "$WAYBAR_HOME/style.css" ]
    [ ! -e "$WAYBAR_HOME/palette.css" ] && [ ! -L "$WAYBAR_HOME/palette.css" ]

    run_waybar_module apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"
    assert_status 0
    [ "$(readlink "$WAYBAR_HOME/config.jsonc")" = "$TEST_ROOT/themes/catppuccin-mocha/waybar/config.jsonc" ]
    [ "$(cat "$WAYBAR_HOME/config.jsonc.backup")" = 'configuração base' ]
    [ -L "$WAYBAR_HOME/style.css" ] && [ -L "$WAYBAR_HOME/palette.css" ]
}

@test "fallback falha sem substituir estilo real" {
    printf 'configuração base\n' > "$WAYBAR_HOME/config.jsonc.backup"
    printf 'meu estilo\n' > "$WAYBAR_HOME/style.css"
    run_waybar_module apply "$TEST_ROOT/themes/no-waybar" "$TEST_ROOT/themes"

    assert_status 1
    [ "$(cat "$WAYBAR_HOME/style.css")" = 'meu estilo' ]
    [ ! -L "$WAYBAR_HOME/config.jsonc" ]
}

@test "fallback não remove link para outro arquivo dentro dos temas" {
    printf 'configuração base\n' > "$WAYBAR_HOME/config.jsonc.backup"
    ln -s "$TEST_ROOT/themes/tokyo-night/kitty/current-theme.conf" "$WAYBAR_HOME/style.css"
    run_waybar_module apply "$TEST_ROOT/themes/no-waybar" "$TEST_ROOT/themes"

    assert_status 1
    [ "$(readlink "$WAYBAR_HOME/style.css")" = "$TEST_ROOT/themes/tokyo-night/kitty/current-theme.conf" ]
}

@test "rollback restaura links do tema após falha do fallback" {
    printf 'configuração base\n' > "$WAYBAR_HOME/config.jsonc.backup"
    run_waybar_module apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"
    assert_status 0

    run env \
        WAYBAR_CONFIG_DIR="$WAYBAR_HOME" \
        XDG_RUNTIME_DIR="$RUNTIME_DIR" \
        PATH="$TEST_ROOT/bin:$PATH" \
        MOCK_PIDS=1234 \
        MOCK_PKILL_FAIL=1 \
        "$TEST_ROOT/scripts/modules/waybar_module" \
        apply "$TEST_ROOT/themes/no-waybar" "$TEST_ROOT/themes"
    assert_status 1

    run_waybar_module rollback "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"
    assert_status 0
    [ "$(readlink "$WAYBAR_HOME/config.jsonc")" = "$TEST_ROOT/themes/catppuccin-mocha/waybar/config.jsonc" ]
    [ -L "$WAYBAR_HOME/style.css" ] && [ -L "$WAYBAR_HOME/palette.css" ]
}

@test "rollback restaura fallback após falha do tema" {
    printf 'configuração base\n' > "$WAYBAR_HOME/config.jsonc.backup"
    run_waybar_module apply "$TEST_ROOT/themes/no-waybar" "$TEST_ROOT/themes"
    assert_status 0
    run_waybar_module apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"
    assert_status 0

    run_waybar_module rollback "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"
    assert_status 0
    [ "$(readlink "$WAYBAR_HOME/config.jsonc")" = config.jsonc.backup ]
    [ ! -L "$WAYBAR_HOME/style.css" ] && [ ! -L "$WAYBAR_HOME/palette.css" ]
    [ "$(cat "$WAYBAR_HOME/config.jsonc.backup")" = 'configuração base' ]
}

@test "rollback restaura exatamente os links anteriores" {
    ln -s "$TEST_ROOT/themes/tokyo-night/waybar/config.jsonc" "$WAYBAR_HOME/config.jsonc"
    ln -s "$TEST_ROOT/themes/tokyo-night/waybar/palette.css" "$WAYBAR_HOME/palette.css"

    run env \
        WAYBAR_CONFIG_DIR="$WAYBAR_HOME" \
        XDG_RUNTIME_DIR="$RUNTIME_DIR" \
        PATH="$TEST_ROOT/bin:$PATH" \
        MOCK_PIDS= \
        "$TEST_ROOT/scripts/modules/waybar_module" \
        apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"
    assert_status 0

    run_waybar_module rollback "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

    assert_status 0
    [ "$(readlink "$WAYBAR_HOME/config.jsonc")" = "$TEST_ROOT/themes/tokyo-night/waybar/config.jsonc" ]
    [ ! -e "$WAYBAR_HOME/style.css" ]
    [ "$(readlink "$WAYBAR_HOME/palette.css")" = "$TEST_ROOT/themes/tokyo-night/waybar/palette.css" ]
}

@test "rollback restaura links após falha no reload" {
    run env \
        WAYBAR_CONFIG_DIR="$WAYBAR_HOME" \
        XDG_RUNTIME_DIR="$RUNTIME_DIR" \
        PATH="$TEST_ROOT/bin:$PATH" \
        MOCK_PIDS=1234 \
        MOCK_PKILL_FAIL=1 \
        "$TEST_ROOT/scripts/modules/waybar_module" \
        apply "$TEST_ROOT/themes/catppuccin-mocha" "$TEST_ROOT/themes"
    assert_status 1

    run env \
        WAYBAR_CONFIG_DIR="$WAYBAR_HOME" \
        XDG_RUNTIME_DIR="$RUNTIME_DIR" \
        PATH="$TEST_ROOT/bin:$PATH" \
        MOCK_PIDS= \
        "$TEST_ROOT/scripts/modules/waybar_module" \
        rollback "$TEST_ROOT/themes/tokyo-night" "$TEST_ROOT/themes"

    assert_status 0
    [ ! -e "$WAYBAR_HOME/config.jsonc" ]
    [ ! -e "$WAYBAR_HOME/style.css" ]
    [ ! -e "$WAYBAR_HOME/palette.css" ]
}
