---
type: workflow
status: done
updated: 2026-12-24
tags:
  - build-a-data-center
  - workflow
---

# EGM Workflow

How the design was made, using the Elephant-Goldfish Model plugin. "Goldfish" reviewers are fresh subagents that see only the documents, not our conversation.

```mermaid
graph LR
    A["/egm:egm-brainstorm"] --> B["concepts_brief.md"]
    B --> C["/egm:egm-draft"]
    C --> D["docs/designs/build-a-data-center-v0.4.md"]
    D --> E["/egm:egm-review"]
    E --> F["consolidated_review_report.md"]
    F --> G["Fix the doc"]
    G -.-> E
```

## 1. Brainstorm (2026-12-15)

Input: the original design doc PDF, asked to build an implementation plan from its Rollout plan. Decided the four open questions A–D and accepted the eight defaults. Output: `concepts_brief.md`.

## 2. Draft (2026-12-15)

Built the formal design doc section by section, for v0.0–v0.4 ([[Decision - Scope v0.0 to v0.4]]). The tutorial order you gave led to the rack/server split, the $0 start and the tiny clearing.

## 3. Review (2026-12-16)

Consolidated mode, all five stages:

| Stage | Reviewer(s) | Report |
| --- | --- | --- |
| 5 Zoom out | simplicity + inventive catalyst | `zoom_out_report.md` |
| 6 Comprehension | naive reader (doc only) | `comprehension_report.md` |
| 7 Critic | design, structure, style | `critic_report.md` |
| 8 Intermediate zoom out | simplicity | `intermediate_zoom_out_report.md` |
| 9 Implementation readiness | readiness, codebase, style | `implementation_readiness_report.md` |

Combined into [[Design Review]].

## Next

The game was built from the doc, and later features were designed in `docs/superpowers/specs/` instead. The doc's own open points are in [[Design Review]].
