# Where this came from

`lib/src` is Ghost.md's markdown editor, from github.com/InfamousVague/glyph at f582d3fe1c783150fa374ad8883ced7469c519db
(2026-12-07), each file at the path it has under that repository's `lib/`: `lib/src/editor/view/line.dart` is Ghost.md's
`lib/editor/view/line.dart`. Only what a note in Uplink uses was brought, and the files that tied it to the rest of
Ghost.md were cut:

| File | What was cut |
| --- | --- |
| `editor/items/items.dart` | rewritten: footnotes, the to-do box, wiki links, an open heading; none of Ghost.md's tags, fields, counters, sums, choices, anchors, swipes, suggestions, linked to-dos or bookmark |
| `editor/commands/task_toggle.dart` | the boards' fences settled with a tick, and the tick's sound |
| `editor/view/line_facts.dart` | the facts for films, places, pictures, board items and fences |
| `editor/tables/tables.dart`, `table_box.dart` | the AI's blanks in a cell and the Fill pill |
| `editor/media/links.dart` | item marks and the plugins' reads |
| `editor/marks/mark_notes.dart` | a filled blank's bracket |
| `art/app_icon.dart`, `art/lucide.g.dart` | Uplink's icons (`uplink_icons`), which draw the same names |

`third_party/flutter_math_fork` is Ghost.md's own copy of flutter_math_fork 0.7.4 (Apache 2.0), as its `UPSTREAM.md` says.

To bring a later change across, diff the glyph file against the one here at the same path.
