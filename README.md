# TripSuggest ✈️

Planejador de viagens com IA: descreva destino, datas e preferências e receba
um roteiro dia a dia em segundos — gerado **no próprio iPhone** (Apple
Foundation Models, iOS 26+) ou, quando o dispositivo não suporta, pela nuvem
(Gemini `gemini-2.5-flash`) de forma transparente. Viagens salvas persistem em
MySQL via API.

## Como funciona

```
Preferências ─▶ ItineraryRouter ──▶ on-device (Foundation Models, ≤ 5 dias)
                     │                    │ qualquer falha
                     └──▶ backend ◀───────┘
                          FastAPI ─▶ Gemini ─▶ MySQL
```

- **Local-first**: privacidade e latência; badge "Gerado no dispositivo".
- **Fallback único e testado**: qualquer falha local cai para a nuvem sem o
  usuário perceber — nunca um beco sem saída.
- **Contratos tipados** em todas as fronteiras (Pydantic ↔ Codable ↔
  `@Generable`).

## Estrutura

| Pasta | Conteúdo |
|-------|----------|
| `ios/` | App SwiftUI — MVVM + Clean Architecture (XcodeGen) |
| `backend/` | FastAPI + SQLAlchemy async + Gemini (`google-genai`) |
| `infra/` | Docker Compose (MySQL 8) + DDL |
| `specs/` | Spec-Driven Development (Spec Kit) |
| `docs/`, `.harness/` | Harness agent-first (mapa, regras, qualidade) |

## Rodando

**Produção (já no ar)**: a API roda em Cloud Run + Cloud SQL —
`https://tripsuggest-api-338293225583.us-central1.run.app` — e o app iOS já
aponta para ela. Basta:

```bash
cd ios && ./bootstrap.sh && open TripSuggest.xcodeproj
```

Guia completo (incl. backend local com Docker):
[specs/001-trip-itinerary-mvp/quickstart.md](specs/001-trip-itinerary-mvp/quickstart.md).

## Desenvolvimento

Agentes e humanos: comecem por [AGENTS.md](AGENTS.md). Gates de verificação:

```bash
python3 scripts/validate_harness.py
cd backend && pytest -q
cd ios && xcodebuild -project TripSuggest.xcodeproj -scheme TripSuggest \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.5' test
```
