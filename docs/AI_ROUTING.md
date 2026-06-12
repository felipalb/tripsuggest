# AI Routing — On-Device vs Cloud

**Summary**: One router (`ItineraryRouter`), one fallback edge
(`GenerateItineraryUseCase`). On-device Foundation Models runs when the device
can AND the trip fits the token budget; everything else — including any local
failure — goes to the backend Gemini path. Both paths produce the identical
Domain `Itinerary`.

## Key decisions

1. **Availability probe** (`LocalAIAvailability`) maps
   `SystemLanguageModel.default.availability` to six states with PT-BR
   user-facing reasons; only `.available` may attempt local generation.
2. **Size gate**: trips > 5 days route `backendOnly(.contentTooLarge)`.
   Budget math (research.md §R3): ~1,200 tokens for instructions +
   `@Generable` schema + prompt, ~550 tokens per generated day; 5 days ≈ 3,950
   of the 4,096-token window. Recalibrate empirically before changing.
3. **Single fallback edge**: `GenerateItineraryUseCase` catches ANY local error
   (throw, guardrail, wrong day count) and retries remotely once. No other
   layer implements fallback; the UI sees one continuous loading state.
4. **Source labeling**: results carry `GenerationSource`
   (`on_device`/`gemini`) end-to-end into the MySQL row and the UI badge.

## Flow

```
PlannerViewModel.generate()
  └─ GenerateItineraryUseCase.execute(request)
       ├─ ItineraryRouter.decide(request)
       │    ├─ availability != .available → backendOnly(reason)
       │    └─ tripDays > 5              → backendOnly(.contentTooLarge)
       ├─ [localFirst] LocalItineraryGenerator (FoundationModels, iOS 26+)
       │    └─ throws → fall through (logged via onLocalFailure)
       └─ RemoteItineraryGenerator → POST /api/v1/itineraries/generate
            └─ backend ItineraryGenerator → Gemini gemini-2.5-flash (JSON mode)
```

## Details

- iOS gating: `FoundationModels` imports exist only in
  `Data/AI/LocalAIAvailability.swift` and `Data/AI/LocalItineraryGenerator.swift`,
  behind `#if canImport(FoundationModels)` + `@available(iOS 26.0, *)`. The
  iOS 17 baseline build must succeed with the SDK absent.
- On-device output schema is `@Generable` (`GenItinerary`/`GenDay`/`GenActivity`)
  with `@Guide(.anyOf(...))` for enum-like strings; date labels are computed
  locally in `pt_BR`, never asked of the model.
- Backend resilience (ported from TheHighers): tenacity retry with exponential
  backoff, `response_schema` JSON mode, lenient JSON parse
  (fences/first-balanced-block) before failing with `502 generation_failed`.
- No Gemini key configured → `503 generation_unavailable` (typed envelope).

## Testing the matrix

| Scenario | How |
|----------|-----|
| Every availability branch | `ItineraryRouterTests` (injected state) |
| Size gate boundary (5/6 days) | `ItineraryRouterTests` |
| Local throw → remote fallback | `GenerateItineraryUseCaseTests` (spy generators) |
| Both paths down → retryable error | `GenerateItineraryUseCaseTests` |
| Gemini malformed JSON → 502 | `backend/tests/test_generate_route.py` |
| No key → 503 | `backend/tests/test_generate_route.py` |

## Pointers

- [../specs/001-trip-itinerary-mvp/research.md](../specs/001-trip-itinerary-mvp/research.md) §R1–R3
- [../ARCHITECTURE.md](../ARCHITECTURE.md) — layer rules
- TheHighers provenance: `AdaptationRouter` / `LocalAIAvailability` (proven in production)
