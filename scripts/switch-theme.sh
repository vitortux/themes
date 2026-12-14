#!/bin/sh

set -eu

scripts_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
themes_root=${THEMES_ROOT:-$(dirname -- "$scripts_dir")}
modules_dir="$scripts_dir/modules"
modules=

lock_dir=${XDG_RUNTIME_DIR:-$HOME/.cache}
mkdir -p "$lock_dir"
lock_file="$lock_dir/theme-switch.lock"

fail() {
    printf 'theme: %s\n' "$*" >&2
    exit 1
}

command -v flock >/dev/null 2>&1 || fail "flock não encontrado."
exec 9>"$lock_file"
flock -n 9 || fail "Outro theme switch está em execução."

discover_modules() {
    modules=

    [ -d "$modules_dir" ] || fail "Diretório de módulos não encontrado: $modules_dir"

    for module_file in "$modules_dir"/*; do
        [ -f "$module_file" ] || continue
        [ -x "$module_file" ] || continue
        [ ! -L "$module_file" ] || continue

        module_name=${module_file##*/}
        case "$module_name" in
            *[!A-Za-z0-9_-]*|'') continue ;;
        esac

        modules="$modules $module_name"
    done
}

show_usage() {
    printf 'Uso: theme-switch [nome-do-tema]\n' >&2
    exit 2
}

list_themes() {
    for theme_path in "$themes_root"/*; do
        [ -d "$theme_path" ] || continue
        [ -L "$theme_path" ] && continue

        theme_name=${theme_path##*/}
        case "$theme_name" in
            scripts|tests) continue ;;
        esac

        printf '%s\n' "$theme_name"
    done | sort
}

select_theme() {
    case "$#" in
        1)
            selected_theme=$1
            ;;
        0)
            command -v rofi >/dev/null 2>&1 ||
                fail "Rofi não encontrado."

            available_themes=$(list_themes)
            [ -n "$available_themes" ] ||
                fail "Nenhum tema encontrado em $themes_root."

            selected_theme=$(printf '%s\n' "$available_themes" |
                rofi -dmenu -i -p "Tema") || exit 0

            [ -n "$selected_theme" ] || exit 0
            ;;
        *)
            show_usage
            ;;
    esac
}

validate_module() {
    module=$1

    case "$module" in
        *[!A-Za-z0-9_-]*|'') return 1 ;;
    esac

    module_file="$modules_dir/$module"
    module_dir=$(CDPATH= cd -- "$modules_dir" 2>/dev/null && pwd) || return 1

    [ -f "$module_file" ] || return 1
    [ ! -L "$module_file" ] || return 1
    [ -x "$module_file" ] || return 1

    module_real=$(readlink -f "$module_file" 2>/dev/null) || return 1
    case "$module_real" in
        "$module_dir"/*) ;;
        *) return 1 ;;
    esac

    owner=$(stat -c '%u' "$module_real" 2>/dev/null) || return 1
    [ "$owner" = "$(id -u)" ] || return 1
}

validate_theme() {
    case "$selected_theme" in
        ''|*[!A-Za-z0-9_-]*)
            fail "Nome de tema inválido: $selected_theme"
            ;;
    esac

    [ -d "$themes_root/$selected_theme" ] ||
        fail "Tema não encontrado: $selected_theme"

    theme_dir=$(readlink -f "$themes_root/$selected_theme" 2>/dev/null) ||
        fail "Tema não encontrado: $selected_theme"

    case "$theme_dir" in
        "$themes_root"/*) ;;
        *) fail "Tema fora de $themes_root: $selected_theme" ;;
    esac

    supported_modules=

    for module in $modules; do
        validate_module "$module" ||
            fail "Módulo inválido ou inseguro: $module"

        module_status=0
        "$modules_dir/$module" validate "$theme_dir" "$themes_root" || module_status=$?
        case "$module_status" in
            0) supported_modules="$supported_modules $module" ;;
            1) continue ;;
            2) fail "Contrato inválido no módulo: $module." ;;
            *) fail "Módulo falhou de forma inesperada: $module (código $module_status)." ;;
        esac
    done
}

activate_theme() {
    previous_theme=$(readlink "$themes_root/current" 2>/dev/null || :)
    previous_theme_dir=
    if [ -n "$previous_theme" ]; then
        previous_theme_dir=$(readlink -f "$themes_root/$previous_theme" 2>/dev/null || :)
    fi
    applied_modules=

    ln -sfnT "$selected_theme" "$themes_root/current" ||
        fail "Não foi possível ativar o tema."

    for module in $supported_modules; do
        if ! "$modules_dir/$module" apply "$theme_dir" "$themes_root"; then
            rollback_modules="$module $applied_modules"

            for rollback_module in $rollback_modules; do
                validate_module "$rollback_module" || continue
                if [ -n "$previous_theme_dir" ]; then
                    "$modules_dir/$rollback_module" rollback "$previous_theme_dir" "$themes_root" >/dev/null 2>&1 || true
                fi
            done

            if [ -n "$previous_theme" ]; then
                ln -sfnT "$previous_theme" "$themes_root/current" || true
            fi
            fail "Falha ao aplicar o módulo: $module"
        fi

        applied_modules="$module $applied_modules"
    done
}

main() {
    discover_modules
    select_theme "$@"
    validate_theme
    activate_theme

    printf 'Tema ativo em disco: %s\n' "$selected_theme"
}

main "$@"
