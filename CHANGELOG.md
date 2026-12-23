# Changelog

## [Unreleased]

### Added

- Dominoes table in Godot, driven only by the hub bridge: bridge client, scene loader, chain that folds at the table
  edge, hand, draw, pass, spectator view, round-end reveal, wide and tall layouts, reduced motion.
- Checkers table in Godot for the three modes: board turned towards the person, movable pieces, capture paths chosen
  square by square, captured piles, promotion, animated moves. The export workflow now runs the headless tests.
- Pool table in Godot for Bola 8: aim by drag with a guide to the ghost ball, fine adjustment, power bar, spin,
  called pocket, ball in hand, magnifier on small screens and playback of the server's tracks. Ball looks and the
  status line are data, ready for Bola 9 and the Brazilian rule.
- Development page (`godot/dev/`) that plays the hub side of the bridge with recorded messages, outside the export.
- Godot 4.8 project in `godot/` with an empty scene and a CI job that exports it for the web, and a secret scan job.
