# Fase 7 — checklist de entrega

## Pronto no repositório

- Banco SQLite com migrações, chaves estrangeiras e validações.
- Backup criptografado com AES-256-GCM, validação do banco e cópia de segurança antes da restauração.
- Exportação CSV com BOM UTF-8 e proteção contra injeção de fórmulas; exportação Excel.
- Notificações de metas com permissão solicitada após ação do usuário.
- Ícones NOTILE CASH para Android e Web.
- Nome, descrição e identidade visual atualizados.
- Testes unitários, de widget e um teste de integração do SQLite presentes no projeto.

## Obrigatório antes da distribuição Release

- [ ] Executar `flutter analyze` e `flutter test` em ambiente limpo.
- [ ] Executar os testes de integracao somente em emulador Android ou aparelho dedicado, sem dados reais. Nunca executar `flutter test integration_test/... -d` em celular com dados pessoais ou de producao.
- [ ] Homologar as oito entregas: calculadora, backup/restauração, CSV/Excel, alertas, calendário, comparativos, ajuda e splash.
- [ ] Testar persistência após fechar e abrir o aplicativo; PDF, compartilhamento, relatórios, valores, datas e acentos.
- [ ] Testar exceções do backup: senha incorreta, arquivo inválido, cancelamento e restauração com retorno automático.
- [ ] Validar o certificado de `android/notile-cash-release.jks`, conferir a impressao digital SHA-256 e verificar a assinatura do APK Release. A existencia do keystore e do key.properties foi confirmada; ambos permanecem ignorados pelo Git.
- [ ] Gerar e testar atualização preservando os dados de uma instalação anterior.
- [ ] Definir versão, código de versão, canal de distribuição e procedimento de suporte.

## Site e conformidade

O repositório contém apenas a aplicação Flutter Web; não contém o site comercial nem dados da empresa. Portanto, não é possível declarar concluídos política de privacidade, termos, cookies, reembolso, formulários LGPD, identificação empresarial ou análise jurídica sem essas informações.

Antes de publicar o site, validar na implementação real: minimização de dados, scripts de rastreamento, acessibilidade (contraste, teclado e textos alternativos), direitos das imagens, ausência de avaliações ou promessas falsas e os canais para solicitações LGPD.
