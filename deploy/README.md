# Demonstração no Render

O serviço web executa a interface e a API da clínica na raiz. A API do governo
simulado responde em `/governo/docs` e usa um banco SQLite próprio. O MySQL 8.4
recebe conexões pelo socket Unix local do contêiner. O esquema e os catálogos são
preparados no início, junto com a conta fictícia `demo@example.test`.

Configure `DEMO_PASSWORD` nas variáveis do serviço com pelo menos 12 caracteres.
O MySQL, a sessão da clínica e a integração com o governo recebem segredos gerados
na inicialização quando os respectivos valores não foram configurados.

O plano gratuito usa armazenamento temporário. Cadastros podem ser perdidos após
inatividade, reinício ou nova implantação. Use exclusivamente dados fictícios.
O envio de e-mails de convite e recuperação exige configuração SMTP própria.

Para uma instalação com dados persistentes, configure um disco para
`CLINICA_STATE_DIR` e mantenha `MYSQL_ROOT_PASSWORD`, `MYSQL_PASSWORD`,
`JWT_SECRET` e `GOVERNO_API_KEY` fixos nas variáveis do serviço desde a primeira
inicialização do disco. O armazenamento persistente exige um plano compatível.
