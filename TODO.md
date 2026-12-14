# TODO

## Antes da próxima revisão

- [x] Confirmar o reload real do Kitty pelo remote control via `load-config`.
- [x] Trocar a mensagem de sucesso para não afirmar que o reload foi confirmado. Exibir que o tema ficou ativo no disco.
- [x] Implementar rollback por módulo no contrato; o rollback executa os módulos aplicados em ordem inversa.
- [x] Remover a dependência de `SIGUSR1` e `$KITTY_PID`; usar socket remoto por PID.

## Portabilidade e segurança

- [ ] Remover completamente a dependência GNU `stat`; manter o owner check atual como substituto seguro até ser portabilizado.
- [ ] Revisar a validação de módulos seguros. Módulo real, executável e pertencente ao usuário já são exigidos.
- [ ] Considerar a remoção de locks ou de verificações se forem excessivas para o tamanho atual do projeto.

## Testes

- [ ] Criar teste mínimo para tema válido.
- [ ] Criar teste mínimo para tema inexistente.
- [ ] Criar teste mínimo para tema que não oferece suporte ao módulo Kitty.
- [ ] Criar teste mínimo para módulo ausente ou inseguro.
- [ ] Testar lock contra duas execuções simultâneas.

## Documentação

- [ ] Criar um README curto com estrutura, uso e contrato dos módulos.
- [ ] Documentar que `listen_on` requer reiniciar as instâncias existentes e que `load-config` confirma o comando recebido pelo Kitty.
- [x] O remote control já faz parte da implementação atual.

## Fora do escopo atual

- [x] Avaliar remote control para confirmação de reload e atualização de todas as instâncias; confirmado por `kitten @ load-config`.
- [ ] Adicionar módulos além do Kitty; a listagem já não exige o módulo Kitty.
- [ ] Implementar geração de configurações por TOML ou templates.
