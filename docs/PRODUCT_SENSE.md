# Product Sense — TripSuggest

**Summary**: TripSuggest turns trip anxiety ("where do I even start?") into a
confident plan in under two minutes. The magic is instant, personalized,
honest itineraries — private when the device allows it.

## Personas

- **A planejadora ocupada** — wants a credible starting plan fast; will edit
  details herself. Values speed and structure over exhaustiveness.
- **O viajante espontâneo** — books a weekend trip on Thursday; needs the app
  to work offline-ish (on-device) and never block on infrastructure.

## Product principles

1. **Suggestions, not bookings.** We propose; the traveler decides. Copy never
   implies a venue is confirmed, open, or priced as stated. Every itinerary
   carries the AI disclaimer and a generation-source badge.
2. **Never a dead end.** Every generation attempt ends in an itinerary or a
   single retryable error. AI availability problems are our problem, not the
   user's.
3. **Privacy is a feature.** On-device generation is preferred and visibly
   labeled ("Gerado no dispositivo") — it is part of the value proposition,
   not an implementation detail.
4. **PT-BR first.** Generated content is Brazilian Portuguese; UI copy too.
   Code and docs are English.

## Domain sensitivity

- Travel plans encode personal context (dates away from home, family
  composition, budget). Treat trip data as sensitive: device-scoped access,
  no analytics on itinerary content, no sharing features without explicit
  consent design.
- Hallucinated venues or prices can ruin real trips and trust — grounded
  generation rules (Constitution IV) are product requirements, not style.

## Pointers

- Feature specs: [product-specs/index.md](product-specs/index.md)
- Constitution: [../.specify/memory/constitution.md](../.specify/memory/constitution.md)
