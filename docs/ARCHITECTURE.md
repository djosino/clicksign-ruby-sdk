# Arquitetura — Clicksign Ruby SDK

Visão de alto nível de como a gem organiza HTTP, resources e configuração. Para rotas e entidades da API, veja [`SPEC.md`](SPEC.md).

---

## Diagrama — requisição típica (resources)

```mermaid
flowchart TB
  subgraph app [Aplicação Ruby]
    CFG[Clicksign.configure]
    SVC[Clicksign::Services#use]
    RES[Clicksign::Resources::*]
  end

  subgraph gem [Gem]
    RC[Resource.client]
    TL[Thread.current :clicksign_client]
    CL[Clicksign::Client]
    EH[ErrorHandler]
    INS[Instrumentation]
    RB[RetryBackoff]
    PARSER[JsonApi::Parser]
  end

  API[(Clicksign API v3)]

  CFG --> CL
  SVC --> TL
  RES --> RC
  RC --> TL
  RC --> CL
  TL -.->|fallback| CL
  CL --> RB
  CL --> INS
  CL --> EH
  CL --> API
  RES --> PARSER
```

1. A aplicação chama `Envelope.create`, `Envelope.filter(...).to_a`, `Webhook.list`, etc.
2. `Resource` resolve o client: `Thread.current[:clicksign_client]` (dentro de `Services#use`) ou `Clicksign.client` (config global).
3. `Client` serializa JSON:API, aplica retry com jitter, publica eventos e mapeia erros HTTP.
4. A resposta é parseada em objetos `Resource` com atributos dinâmicos.

---

## Diagrama — bulk requirements

`BulkRequirement` segue a mesma resolução dos resources: dentro de `Services#use`, usa o client de bulk do service; fora dele, o client de bulk global memoizado.

```mermaid
flowchart LR
  BR[BulkRequirement.create]
  OPS[JsonApi::Operations::BulkRequirement]
  TL{Services#use ativo?}
  SBOC[Client#bulk_operations_client]
  BOC[Clicksign.bulk_operations_client]
  API[(POST .../bulk_requirements)]

  BR --> OPS
  BR --> TL
  TL -->|sim| SBOC
  TL -->|não| BOC
  SBOC --> API
  BOC --> API
  API --> ARP[AtomicResultsParser]
  ARP --> RSP[BulkRequirement::Response]
```

---

## Diagrama — webhook (entrada)

Cadastro na API usa `Resources::Webhook` (fluxo resources). Validação do callback é independente:

```mermaid
flowchart TB
  subgraph outbound [Saída — sua app chama API]
    WH[Resources::Webhook.create]
    CL[Clicksign::Client]
  end

  subgraph inbound [Entrada — Clicksign chama você]
    CTRL[Seu controller]
    MOD[Clicksign::Webhook.verify_signature!]
  end

  WH --> CL
  API[(Clicksign)] --> CTRL
  CTRL --> MOD
```

---

## Camadas e responsabilidades

| Camada | Arquivo(s) | Papel |
|--------|------------|-------|
| Entrada | `lib/clicksign.rb` | `configure`, `client`, `bulk_operations_client`, `on_*` |
| Config | `configuration.rb` | `api_key`, `environment`, timeouts, `max_retries`, `logger` |
| Multi-conta | `services.rb` | `Services#use` → thread-local client |
| HTTP | `client.rb` | GET/POST/PATCH/DELETE, retry, instrumentação |
| Bulk HTTP | `json_api/bulk_operations_client.rb` | POST atomic; retry só em 429 ou conexão não aberta |
| Backoff | `retry_backoff.rb` | Exponential + full jitter |
| Política de retry | `retry_policy.rb` | O que pode ser repetido (`POST`/`PATCH` restritos) |
| Resources | `resource.rb`, `resources/**` | CRUD, `QueryProxy`, paginação |
| JSON:API | `serializer.rb`, `parser.rb`, `query_builder.rb` | Payload e filtros |
| Bulk ops | `operations/bulk_requirement.rb`, `atomic_results_parser.rb` | Montagem e parse de slots |
| Erros | `errors.rb`, `error_handler.rb` | Exceções + metadados HTTP |
| Webhook HMAC | `webhook.rb` | Verificação de assinatura (entrada) |
| Observabilidade | `instrumentation.rb` | Eventos `:request`, `:retry`, `:error` |

---

## Dois caminhos de configuração HTTP

| Modo | Quem define o token | Uso |
|------|---------------------|-----|
| **Global** | `Clicksign.configure` → `Clicksign.client` | Single-tenant, scripts, console |
| **Por contexto** | `Services.new(...)` → `use { }` | Multi-tenant, Sidekiq por conta |

`Clicksign::Client.new` é o terceiro caminho: instância explícita, sem `Resources` (HTTP manual).

---

## Retry e instrumentação

```mermaid
sequenceDiagram
  participant C as Client
  participant RB as RetryBackoff
  participant I as Instrumentation
  participant API as API

  C->>API: tentativa N
  alt falha transitória, seguro repetir e tentativas restantes
    API-->>C: erro
    C->>I: publish :request
    C->>I: publish :error
    C->>RB: delay(attempt)
    C->>I: publish :retry
    C->>C: sleep
    C->>API: tentativa N+1
  else sucesso
    API-->>C: 2xx + body
    C->>I: publish :request
  end
```

O que é seguro repetir (`RetryPolicy`), igual em `Client` e `BulkOperationsClient`:

| Falha | `GET`, `PUT`, `DELETE` | `POST`, `PATCH` |
|-------|------------------------|-----------------|
| 429 | repete | repete |
| Conexão não aberta (`Net::OpenTimeout`, `ECONNREFUSED`) | repete | repete |
| Timeout de leitura ou escrita | repete | não repete |
| 5xx | repete | não repete |

O `Net::HTTP` ainda reenvia uma vez `GET`, `PUT` e `DELETE` em algumas falhas de rede, fora da contagem de `max_retries` e dos hooks.

Diferenças do `BulkOperationsClient`: o backoff não considera `Retry-After`, e `Net::WriteTimeout` não é convertido em `Clicksign::TimeoutError`.

---

## Recursos nested e contexto de envelope (`@_parent_id`)

Recursos nested (Document, Signer, Requirement, SignatureWatcher) precisam do `envelope_id` do pai para montar `base_path` em operações de instância (`update`, `delete`, `reload`).

O padrão adotado é `@_parent_id`: um atributo privado definido em `load_data` e propagado por `build_instance(data, parent_id: envelope_id)`.

**Fluxo:**

```
Envelope.list_documents(id)
  → Resource.nested_list(parent_id, ...)
    → build_instance(item, parent_id: id)    # @_parent_id = envelope_id
      → document.update(...)
        → base_path → "/envelopes/#{@_parent_id}/documents"
```

**Fallback:** quando `@_parent_id` é nil (ex: instância construída via `list_for_document`), `base_path` tenta `relationships.dig('envelope', 'data', 'id')`. Se ambos forem nil, levanta `Clicksign::Error` com mensagem descritiva em vez de interpolar `nil` na URL.

> **Limitação:** `Event` não suporta `retrieve`, `update`, `delete` nem `reload` — API expõe apenas `GET` (list) e `POST` (create). Esses métodos levantam `NotImplementedError`.

---

## Stack

| Tecnologia | Uso |
|------------|-----|
| Ruby ≥ 3.0 | Runtime |
| `net/http`, `json`, `uri` | Únicas deps de produção |
| OpenSSL (stdlib) | HMAC de webhooks |

---

## Limitações de design

| Limitação | Detalhe |
|-----------|---------|
| **Sem connection pool** | Cada HTTP = `Net::HTTP.start` novo; em Puma de alta concorrência pode doer em latência/TCP |
| **`Thread.current` em `Services#use`** | OK em Puma/Sidekiq; **não** confiável com Falcon, async-ruby ou Fibers filhos |

Mitigações e cenários: [examples/08-production-limitations.md](examples/08-production-limitations.md).

---

## Documentação relacionada

| Tópico | Link |
|--------|------|
| Fluxo notarial | [WORKFLOW.md](WORKFLOW.md) |
| Receitas | [examples/](examples/) |
| Erros comuns | [TROUBLESHOOTING.md](TROUBLESHOOTING.md) |
| Logs e métricas | [OBSERVABILITY.md](OBSERVABILITY.md) |
| Mapa de API | [SPEC.md](SPEC.md) |
