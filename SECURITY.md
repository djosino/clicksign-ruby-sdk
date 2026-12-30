# Segurança

## Como reportar uma vulnerabilidade

**Não abra Issue, Pull Request ou discussão pública com detalhes.**

Use o relato privado do GitHub: aba **Security** deste repositório, botão **Report a vulnerability**. Se o botão não aparecer, avise o mantenedor ([djosino](https://github.com/djosino)) diretamente, por um canal privado, antes de publicar qualquer detalhe.

Informe a versão da gem e do Ruby, o impacto e os passos para reproduzir, sempre com dados fictícios. Não envie tokens, secrets nem documentos reais.

Este é um cliente **não oficial**. Vulnerabilidades na plataforma ou na API da Clicksign devem ser reportadas à própria Clicksign.

## Dados sensíveis que a gem manipula

- Token da API (header `Authorization`) e secret de webhook.
- Dados pessoais de signatários e usuários (nome, e-mail, telefone, documento, data de nascimento).
- Conteúdo de documentos e evidências de assinatura.

## Práticas para quem usa a gem

- Guarde token e secret em variável de ambiente ou cofre de segredos, nunca no repositório. Use tokens diferentes em sandbox e produção.
- Valide o header `Content-HMAC` sobre o corpo bruto do webhook, com `Clicksign::Webhook.verify_signature!`, antes de processar o conteúdo.
- `response_body`, `response_headers` e mensagens de erro podem conter dados pessoais: filtre antes de enviar a logs ou a serviços de monitoramento.
- Mantenha `base_url` em HTTPS e apontando para um destino confiável: o token é enviado para ele.

## Práticas para quem contribui

- Specs, exemplos e documentação usam apenas dados fictícios, sem chamadas à rede real.
- Credenciais de publicação ficam só nos secrets do GitHub Actions.
