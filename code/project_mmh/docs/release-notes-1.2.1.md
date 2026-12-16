# Klinik v1.2.1 — Release Notes

**Date:** September 3, 2026
**Previous version:** v1.2.0

---

## Summary

This release rounds out the Notes module with full edit and delete support for every note type (pre-patients, material lists, and quotes), redesigns the quote-capture flow to make it much faster, and fixes two layout bugs in Agenda/Home and in the odontogram.

---

## ✨ New

### Notes module — full edit and delete support
- **Pre-patients:** all fields (name, phone, likely treatment, notes) can now be edited, and the record can be deleted with a confirmation prompt.
- **Material lists:** can now be edited (name, associated clinic, items) and deleted. Deleting a list that has quotes attached now explicitly warns how many quotes will be deleted along with it (the cascading delete already existed at the database level; it's now surfaced to the user before they confirm).
- **Quotes:** now have their own detail screen where the supplier and items can be edited and the quote deleted individually — previously quotes could only be created, with no way to fix them afterward.

### Faster quote capture
- When creating a quote, its item list **no longer starts from scratch**: it's automatically pre-filled with the items from the source material list (name and quantity), ready for the student to just fill in each item's price.
- New inline-price checklist: each item's price field sits directly in its row (no separate sheet to open), and the keyboard automatically jumps to the next item's price when you press "next"/Enter — a full quote can be entered start to finish without touching the screen between prices.
- Item name, quantity, and unit remain editable when they need a correction (for example, to match exactly what a given supplier offers).

### WhatsApp contact on the patient record
- An already-registered patient's record (not just a pre-patient's) now has a button to contact them directly on WhatsApp, when a phone number is on file.

## 🐛 Fixes

- **Academic period selector:** on Home and on Treatments, the iOS-style wheel picker for choosing a period wouldn't let you pick one when only a single period was available. It's now replaced with the same list-style selector already used for choosing a clinic.
- **Odontogram — bridge tracing:** while tracing a bridge, the "Select the bridge's final tooth" banner rendered inside an unconstrained-width container, breaking the layout of the whole dental arch. It now renders in a fixed, full-width banner above the odontogram.

---

## Technical details

- No database schema changes in this release — cascading quote deletion was already supported since migration v4 (introduced in v1.2.0); this release only surfaces it in the UI.
- New `CotizacionItemChecklist` widget (inline price + keyboard chaining), kept separate from the existing item editor still used by material lists.
- `flutter analyze`: 0 issues. `flutter test`: 73/73 passing.

---

## Pull requests included

- **#5** — Fix/selector periodo y odontograma
- **#6** — Feat/implementa notas y cotizaciones

---

## Deferred to a future release

- Capturing material lists or quotes from a photo or PDF (local text recognition) — was out of scope in the Notes module's original design.
- Linking a general note to a specific patient (general notes are currently standalone).
