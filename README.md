# Theme Switcher

Aplicador simples de temas para desktop Linux/Hyprland. Cada tema fica em uma pasta própria e pode fornecer configurações para diferentes programas.

O sistema atual usa módulos para aplicar configurações sem duplicar a lógica central.

## Dependências

### Necessárias

- POSIX `sh`
- `flock`
- `pgrep`
- `readlink`
- `stat`
- `Rofi`, apenas para o modo interativo
- `Kitty`, `kitten` e remote control habilitado

### Kitty

Ative o socket local no `~/.config/kitty/kitty.conf`:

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
│       └── kitty              # Módulo do Kitty
├── tokyo-night/
│   └── kitty/
│       └── current-theme.conf
└── catppuccin-mocha/
    └── kitty/
        └── current-theme.conf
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

1. Seleciona o nome do tema.
2. Valida o nome e o diretório.
3. Executa `validate` em todos os módulos.
4. Adquire um lock exclusivo.
5. Atualiza o symlink `current`.
6. Executa `apply` em cada módulo.
7. Em falha:
   - executa rollback do módulo que falhou;
   - executa rollback dos módulos já aplicados, na ordem inversa;
   - restaura `current` para o tema anterior.

A troca simultânea de dois temas é impedida pelo `flock`.

## Módulo Kitty

O módulo envia `load-config` para todas as instâncias Kitty do usuário atual usando remote control:

```sh
kitten @ --to "unix:@kitty-$pid" load-config <arquivo>
```

O switcher considera sucesso apenas quando:

- existe pelo menos uma instância;
- todas as instâncias encontradas retornaram sucesso;
- o tema escolhido existe em `current`.

## Testes

Execute as suítes com Bats:

```sh
bats tests
```

Os testes criam diretórios temporários e mocks isolados. A suíte cobre 14 casos da lógica central e do módulo Kitty, mas não inicia instâncias reais nem confirma reload visual.

## Limitações atuais

- somente o Kitty possui módulo neste momento;
- módulos são considerados obrigatórios;
- rollback externo não é garantido para novos módulos;
- `stat -c` depende de implementação GNU;
- geração por TOML/templates não está implementada;
- o tema ativo precisa estar dentro de `~/.config/themes`.

## Criando um novo módulo

1. Crie `scripts/modules/<nome>`.
2. Use apenas nome seguro: letras, números, `_` ou `-`.
3. Não use symlinks.
4. Faça o arquivo executável.
5. Implemente `validate`, `apply` e `rollback`.
6. Adicione o nome em `modules` no `switch-theme.sh`.
7. Valide todas as mudanças em um tema temporário.

Módulos devem ser arquivos locais e pertencentes ao usuário.
