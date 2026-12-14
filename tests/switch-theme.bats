#!/usr/bin/env bats

load helpers

setup() {
    make_test_root
    export WAYBAR_CONFIG_DIR="$TEST_ROOT/waybar-home"
    mkdir -p "$WAYBAR_CONFIG_DIR"
}

teardown() {
    clean_test_root
}

@test "list_themes não inclui scripts ou tests" {
    mkdir -p "$TEST_ROOT/themes/scripts" "$TEST_ROOT/themes/tests"

    function_dir="$TEST_ROOT/scripts"
    list_output=$(awk '/^list_themes\(\) \{/{copy=1} copy{print} /^\}/{if(copy){exit}}' "$TEST_ROOT/scripts/switch-theme.sh" > "$TEST_ROOT/list_themes.sh")

    run sh -c 'themes_root=$1
. "$2"
list_themes' sh "$TEST_ROOT/themes" "$TEST_ROOT/list_themes.sh"

    assert_status 0
    [[ "$output" != *scripts* ]]
    [[ "$output" != *tests* ]]
    [[ "$output" == *tokyo-night* ]]
    [[ "$output" == *catppuccin-mocha* ]]
}

@test "tema sem Waybar continua ativando current" {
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

@test "troca Waybar entre tema e configuração base" {
    make_mock_binaries
    mkdir -p "$TEST_ROOT/themes/catppuccin-mocha/waybar"
    printf '{}\n' > "$TEST_ROOT/themes/catppuccin-mocha/waybar/config.jsonc"
    printf '/* style */\n' > "$TEST_ROOT/themes/catppuccin-mocha/waybar/style.css"
    printf '/* palette */\n' > "$TEST_ROOT/themes/catppuccin-mocha/waybar/palette.css"
    printf 'configuração base\n' > "$WAYBAR_CONFIG_DIR/config.jsonc.backup"

    for theme in catppuccin-mocha tokyo-night catppuccin-mocha; do
        run env \
            MOCK_PIDS=1234 \
            MOCK_LOG="$TEST_ROOT/kitten.log" \
            THEMES_ROOT="$TEST_ROOT/themes" \
            XDG_RUNTIME_DIR="$TEST_ROOT" \
            PATH="$TEST_ROOT/bin:$PATH" \
            "$TEST_ROOT/scripts/switch-theme.sh" "$theme"

        assert_status 0
        assert_current "$theme"
        if [ "$theme" = tokyo-night ]; then
            [ "$(readlink "$WAYBAR_CONFIG_DIR/config.jsonc")" = config.jsonc.backup ]
            [ ! -L "$WAYBAR_CONFIG_DIR/style.css" ]
            [ ! -L "$WAYBAR_CONFIG_DIR/palette.css" ]
        else
            [ "$(readlink "$WAYBAR_CONFIG_DIR/config.jsonc")" = "$TEST_ROOT/themes/catppuccin-mocha/waybar/config.jsonc" ]
            [ -L "$WAYBAR_CONFIG_DIR/style.css" ]
            [ -L "$WAYBAR_CONFIG_DIR/palette.css" ]
        fi
    done
    [ "$(cat "$WAYBAR_CONFIG_DIR/config.jsonc.backup")" = 'configuração base' ]
}

@test "falha posterior restaura links Waybar anteriores ao fallback" {
    make_mock_binaries
    mkdir -p "$TEST_ROOT/themes/catppuccin-mocha/waybar"
    for name in config.jsonc style.css palette.css; do
        printf 'tema\n' > "$TEST_ROOT/themes/catppuccin-mocha/waybar/$name"
        ln -s "$TEST_ROOT/themes/catppuccin-mocha/waybar/$name" "$WAYBAR_CONFIG_DIR/$name"
    done
    printf 'configuração base\n' > "$WAYBAR_CONFIG_DIR/config.jsonc.backup"
    ln -sfnT catppuccin-mocha "$TEST_ROOT/themes/current"
    cat > "$TEST_ROOT/scripts/modules/zzz_failure" <<'EOF'
#!/bin/sh
case "$1" in
    validate|rollback) exit 0 ;;
    apply) exit 1 ;;
esac
exit 2
EOF
    chmod +x "$TEST_ROOT/scripts/modules/zzz_failure"

    run env \
        MOCK_PIDS=1234 \
        MOCK_LOG="$TEST_ROOT/kitten.log" \
        THEMES_ROOT="$TEST_ROOT/themes" \
        XDG_RUNTIME_DIR="$TEST_ROOT" \
        PATH="$TEST_ROOT/bin:$PATH" \
        "$TEST_ROOT/scripts/switch-theme.sh" tokyo-night

    assert_status 1
    assert_current catppuccin-mocha
    for name in config.jsonc style.css palette.css; do
        [ "$(readlink "$WAYBAR_CONFIG_DIR/$name")" = "$TEST_ROOT/themes/catppuccin-mocha/waybar/$name" ]
    done
    [ "$(cat "$WAYBAR_CONFIG_DIR/config.jsonc.backup")" = 'configuração base' ]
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
    cat > "$TEST_ROOT/scripts/modules/kitty_module" <<'EOF'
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
    chmod +x "$TEST_ROOT/scripts/modules/kitty_module"

    run env \
        MOCK_ROLLBACK_MARKER="$TEST_ROOT/rollback.called" \
        THEMES_ROOT="$TEST_ROOT/themes" \
        XDG_RUNTIME_DIR="$TEST_ROOT" \
        "$TEST_ROOT/scripts/switch-theme.sh" catppuccin-mocha

    assert_status 1
    assert_current tokyo-night
    [ -f "$TEST_ROOT/rollback.called" ]
}
