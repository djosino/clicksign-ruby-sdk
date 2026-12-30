# clicksign-ruby-sdk

Gem Ruby **não oficial** para a API v3 da Clicksign (JSON:API), publicada no RubyGems.

- Ruby >= 3.0, sem dependências de runtime (só a biblioteca padrão).
- Testes: `bundle exec rspec`. Lint: `bundle exec rubocop`. O CI roda Ruby 3.0 a 3.4.
- Código em `lib/clicksign/`: `client.rb` (HTTP e retry), `resource.rb` (CRUD e consultas), `resources/`, `json_api/`, `webhook.rb` (HMAC).
- Versão: o arquivo `REVISION` é a única fonte. Push em `release/*` publica a gem.
- Autenticação: header `Authorization: <token>`, **sem** `Bearer`.
- Mapa de resources e rotas: `docs/SPEC.md`.

## Code Review Rules

Escreva a revisão em pt-BR. **P0**: vazamento de credencial ou dado pessoal, falha na validação de webhook ou no TLS, risco na publicação da gem. **P1**: quebra da API pública, gem que instala e não funciona, operação errada ou duplicada na API.

### Credenciais e dados (P0)

- `api_key`, header `Authorization` e secret de webhook nunca aparecem em log, mensagem de exceção ou payload de instrumentação.
- Payload de `on_request`, `on_retry` e `on_error` não ganha headers, query string nem corpo: filtros e corpos carregam dados de signatários.
- `Webhook` mantém comparação em tempo constante (`OpenSSL.fixed_length_secure_compare`), rejeita secret vazio e assinatura ausente.
- Não desligar a verificação de TLS. Mudança nas URLs de `ENVIRONMENTS` ou no `base_url` padrão altera para onde o token é enviado.
- Specs, fixtures, docs e exemplos usam só dados fictícios (`example.com`, IDs como `aaaaaaaa-aaaa-...`), nunca token, UUID ou documento reais.
- Mudança em `.github/workflows/` que exponha `RUBYGEMS_API_KEY`, amplie permissões ou gatilhos, ou publique sem passar por testes e lint.

### API pública e compatibilidade (P1)

- Remover ou renomear classe, método ou keyword argument, mudar padrão de `Configuration`, `Client` ou `Services`, ou mudar tipo de retorno (`list` devolve `Array`; `filter`, `order` etc. devolvem `QueryProxy`). Só é aceitável se o PR declarar a quebra e a registrar no `CHANGELOG.md`.
- Mudar a hierarquia de `Clicksign::Error`, o que é `retryable?`, o mapeamento de status HTTP ou as chaves dos payloads de instrumentação: integradores fazem `rescue` e leem essas chaves.
- Método de instância novo em `Resource` ou subclasse com nome de atributo da API (`status`, `name`, `kind`): ele esconde o atributo lido por `method_missing`.

### Comportamento em runtime (P1)

- Ampliar o retry automático (novos erros, novos verbos, mais tentativas por padrão): repetir uma escrita pode duplicar envelope ou notificação.
- Chamada HTTP em resource usa o `client` do resource, que respeita `Services#use` (multi-conta), e não um client global.
- `Thread.current[:clicksign_client]` é sempre restaurado com `ensure`. Estado global mutável novo precisa ser seguro entre threads.
- Exceção em callback de instrumentação não pode interromper a requisição.
- Instância de recurso aninhado é criada com `parent_id`, senão `reload`, `update` e `delete` perdem o caminho.
- Parâmetros de consulta vão no hash `params`, nunca embutidos no `path` (seriam sobrescritos).

### Resources novos ou alterados (P1)

- Confira rota e verbo em `docs/SPEC.md` (ex.: `Membership#update` usa `PUT`; `Signer` e `Requirement` não têm update).
- `resource_type` explícito, e `endpoint` quando a rota difere dele (`/auto_signature/terms`).
- Operação de instância sem rota na API levanta `NotImplementedError`.

### Pacote e release (P1)

- Nenhuma dependência de runtime nova. `require` em `lib/` de biblioteca que deixou de ser default gem (ex.: `base64`) quebra em Ruby recente.
- O `.gemspec` só empacota `lib/**/*.rb`, `README.md` e `REVISION`: arquivo de outro tipo lido em runtime não vai na gem.
- Nada de recurso de Ruby acima de 3.0.
- Mudança em `REVISION` exige a entrada correspondente no `CHANGELOG.md`.

### Testes (P1)

- Mudança de comportamento em `lib/` vem com spec que falharia sem ela, incluindo o caminho de erro.
- Specs usam WebMock e `JsonApiFixtures`: sem rede real e sem cassettes.
