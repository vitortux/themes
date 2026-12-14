# Theme Switcher

Aplicador simples de temas para desktop Linux/Hyprland. Cada tema fica em uma pasta própria e pode fornecer configurações para diferentes programas.

O sistema atual usa módulos para aplicar configurações sem duplicar a lógica central.

## Dependências

### Necessárias

- POSIX `sh`
- `flock`
- `readlink`
- `stat`
- `Rofi`, apenas para o modo interativo

### Kitty (módulo opcional)

Requer `pgrep`, `kitten` e remote control habilitado. Ative o socket local no `~/.config/kitty/kitty.conf`:

```conf
allow_remote_control socket-only
listen_on unix:@kitty-{kitty_pid}
```

É necessário reiniciar instâncias do Kitty já abertas depois dessa configuração.

Cada instância cria seu próprio socket abstrato, evitando conflito entre múltiplas instâncias independentes.

## Estrutura

```text
~/.config/themes/
├── current                    # Symlink para o tema ativo
├── scripts/
│   ├── switch-theme.sh        # Script principal
│   └── modules/
│       ├── kitty_module       # Módulo do Kitty
│       └── waybar_module      # Módulo do Waybar
├── tokyo-night/
│   └── kitty/
│       └── current-theme.conf
└── catppuccin-mocha/
    ├── kitty/
    │   └── current-theme.conf
    └── waybar/
        ├── config.jsonc
        ├── style.css
        └── palette.css
```

Os nomes dos temas devem usar apenas letras, números, `_` ou `-`.

## Uso

### Por nome

```sh
theme-switch tokyo-night
```

### Interativamente

```sh
theme-switch
```

O modo interativo abre o Rofi e lista os diretórios reais disponíveis em `~/.config/themes`.

O script também aceita uma raiz alternativa:

```sh
THEMES_ROOT=/outro/caminho theme-switch tokyo-night
```

## Contrato do módulo

Os módulos são scripts executáveis em `scripts/modules/`.

Cada módulo deve responder a:

```sh
module validate <theme-dir> <themes-root>
module apply <theme-dir> <themes-root>
module rollback <previous-theme-dir> <themes-root>
```

### `validate`

Verifica se o tema contém os arquivos necessários.

Não deve alterar arquivos do sistema.

### `apply`

Aplica o tema ao programa correspondente.

Pode mostrar erros no stderr.

### `rollback`

Restaura ou recarrega o tema anterior.

Não pode depender do tema que acabou de falhar.

## Códigos de saída

- `0`: operação concluída;
- `1`: configuração ausente ou operação não aplicada;
- `2`: argumentos ou contrato inválido;
- outros códigos: falha inesperada.

## Fluxo de aplicação

1. Adquire um lock exclusivo.
2. Seleciona e valida o tema.
3. Executa `validate` em todos os módulos; status `1` significa que o módulo não se aplica e é ignorado.
4. Atualiza o symlink `current`.
5. Executa `apply` em cada módulo suportado.
6. Em falha:
   - executa rollback do módulo que falhou;
   - executa rollback dos módulos já aplicados, na ordem inversa;
   - restaura `current` para o tema anterior.

A troca simultânea de dois temas é impedida pelo `flock`.

## Módulo Kitty

O módulo usa `pgrep` para encontrar instâncias Kitty do usuário atual e envia `load-config` usando remote control:

```sh
kitten @ --to "unix:@kitty-$pid" load-config <arquivo>
```

O switcher considera sucesso apenas quando:

- existe pelo menos uma instância;
- todas as instâncias encontradas retornaram sucesso;
- o tema escolhido existe em `current`.

### Waybar (módulo opcional)

Requer `pgrep` e `pkill`. Um tema Waybar fornece `waybar/config.jsonc`, `waybar/style.css` e `waybar/palette.css`; o módulo cria symlinks em `~/.config/waybar` e envia `SIGUSR2` às instâncias Waybar do usuário. Se Waybar não estiver rodando, os links ficam preparados para a próxima inicialização.

Na primeira ativação, faça backup e mova arquivos reais desses três caminhos; o módulo não os substitui. Quando o tema não oferece Waybar, o módulo usa `~/.config/waybar/config.jsonc.backup` como base e remove os links de estilo gerenciados, deixando o Waybar procurar seu estilo padrão. Se o backup estiver ausente ou for inválido, o módulo avisa e mantém a configuração atual.

O backup deve ser um arquivo regular legível e não é sobrescrito. O módulo recusa substituir links não gerenciados. A entrega de `SIGUSR2` confirma apenas que o sinal foi enviado, não que a configuração foi carregada sem erros; a ação do sinal depende da configuração e o estilo pode depender dos argumentos de inicialização.

## Testes

Execute as suítes com Bats:

```sh
bats -r tests
```

Os testes criam diretórios temporários e mocks isolados. A suíte cobre a lógica central e os módulos Kitty e Waybar com mocks; não inicia aplicações reais nem confirma o reload visual.

## Limitações atuais

- apenas o Waybar tem fallback para a configuração base; outros módulos ausentes mantêm a configuração anterior;
- Waybar confirma a entrega do sinal de reload, não o carregamento sem erros;
- `stat -c` depende de implementação GNU;
- geração por TOML/templates não está implementada;
- o tema ativo precisa estar dentro de `~/.config/themes`.

## Criando um novo módulo

1. Crie `scripts/modules/<nome>`.
2. Use apenas nome seguro: letras, números, `_` ou `-`.
3. Não use symlinks.
4. Faça o arquivo executável.
5. Implemente `validate`, `apply` e `rollback`.
6. O switcher descobre o módulo automaticamente; teste o caso em que um tema não o oferece.
7. Valide todas as mudanças em um tema temporário.

Módulos devem ser arquivos locais e pertencentes ao usuário.
