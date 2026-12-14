# TODO

## Antes da próxima revisão

- [x] Confirmar o reload real do Kitty pelo remote control via `load-config`.
- [x] Trocar a mensagem de sucesso para não afirmar que o reload foi confirmado. Exibir que o tema ficou ativo no disco.
- [x] Implementar rollback por módulo no contrato; o rollback executa os módulos aplicados em ordem inversa.
- [x] Remover a dependência de `SIGUSR1` e `$KITTY_PID`; usar socket remoto por PID.
- [x] Evitar que o módulo Kitty seja confundido com uma instância Kitty, renomeando-o para `kitty_module`.
- [ ] Fazer backup dos arquivos reais de `~/.config/waybar` antes de substituí-los por symlinks do módulo.
- [ ] Filtrar o seletor Rofi para listar somente temas, excluindo `scripts/` e `tests/`.

## Portabilidade e segurança

- [ ] Remover completamente a dependência GNU `stat`; manter o owner check atual como substituto seguro até ser portabilizado.
- [ ] Revisar a validação de módulos seguros. Módulo real, executável e pertencente ao usuário já são exigidos.
- [ ] Considerar a remoção de locks ou de verificações se forem excessivas para o tamanho atual do projeto.

## Testes

- [x] Criar suíte Bats para tema válido e tema inexistente.
- [x] Criar teste Bats para tema que não oferece suporte ao módulo Kitty.
- [x] Criar teste Bats para módulo ausente ou inseguro.
- [x] Criar testes Bats para lock e concorrência.

## Documentação

- [x] Criar README com estrutura, uso e contrato dos módulos.
- [x] Documentar que `listen_on` requer reiniciar instâncias existentes e que `load-config` confirma o comando recebido pelo Kitty.
- [x] O remote control já faz parte da implementação atual.

## Fora do escopo atual

- [x] Avaliar remote control para confirmação de reload e atualização de todas as instâncias; confirmado por `kitten @ load-config`.
- [x] Adicionar módulo opcional Waybar sem exigir suporte em todos os temas.
- [x] Usar `config.jsonc.backup` como fallback do Waybar quando o tema não fornecer esse módulo.
- [ ] Implementar fallback para a configuração base dos demais aplicativos quando o tema não fornecer o módulo (adiado).
- [ ] Implementar geração de configurações por TOML ou templates.
