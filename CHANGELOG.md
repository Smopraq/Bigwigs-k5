# Changelog

## Unreleased
- Chromaggus: after the first real breath cast, the second breath bar is re-synced to exactly 30 s later (tonight's BWL log: breaths alternate every 30.0 s, each repeats every 60 s; the 58 s + 2 s cast value was already right). Previously the second-breath bar vanished at the first cast. Untested in game.
- Chromaggus: the next-breath countdown no longer disappears when a breath cast is missed. It keeps predicting the next two cycles until a real cast re-syncs it, and the leftover "First/Second Breath" bars are now removed on the first real cast. Untested in game.
- README: new "What K5 adds" overview and a "Why timers must adjust" section with spread data from real Molten Core and BWL logs.

## 3.0.1
- BWL timers retuned from two full real runs: Broodlord first Blast Wave 14 s, first Knock Away 15 s, Knock Away repeat 18 s; Flamegor first Frenzy 3 s; Nefarian Shadow Flame 14 s.
- New BWL bars (values from real log data, untested in game): Broodlord Cleave, Vaelastrasz Cleave / Tail Sweep / Fire Nova, Flamegor Fire Nova, Nefarian Tail Lash. Each has its own option toggle.

## 3.0.0
- Initial public release.
