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
| `editor/code/stream/js_mode.dart` | `package:archive`'s gzip for dart:io's, so the editor builds for the web |
| `art/app_icon.dart`, `art/lucide.g.dart` | Uplink's icons (`uplink_icons`), which draw the same names |
| `art/wisp_kit.dart` | changed: the heat's program is `shaders/wisp_bend.frag` shipped by this package (pubspec.yaml), read as `packages/uplink_notes/…` in the app and by its bare name in the package's own tests |

`third_party/flutter_math_fork` is Ghost.md's own copy of flutter_math_fork 0.7.4 (Apache 2.0), as its `UPSTREAM.md` says.

`test/editor` is Ghost.md's `test/editor` for what was brought, with `test/support` standing in for the parts of its
app the tests draw under (the root, the preferences, the column and the peek) and `test/assets` holding its
stylesheets and faces. The cases of what was cut are left out, each file saying which.

To bring a later change across, diff the glyph file against the one here at the same path.
