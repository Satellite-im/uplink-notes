/// A note's page: the editor over the whole of it, as Ghost.md's note screen draws one (lib/note/note_screen.dart),
/// with its Format bar (lib/note/format_bar.dart) above the keyboard on a phone and at the page's foot on a wide window.
///
/// The words are the page's own while it is open: it is told every change ([NotePage.onChange]), and words that change
/// from elsewhere (another device's edit, merged) are handed in through [NotePage.text], put into the editor as the
/// least change that makes them, so the caret and what is being typed stay where they are.
library;

import 'package:flutter/widgets.dart' hide Decoration;
import 'package:glacier/glacier.dart';

import '../editor/editor.dart';
import '../editor/editor_widget.dart';
import '../editor/items/items.dart';
import '../editor/marks/marks.dart';
import '../editor/media/links.dart';
import '../editor/tables/tables.dart';
import '../editor/view/editor_view.dart';
import '../note/format_bar.dart';
import '../note/note_editor.dart';

class NotePage extends StatefulWidget {
  const NotePage({super.key, required this.text, required this.onChange, this.onOpenLink, this.placeholder = 'Write something.', this.readOnly = false, this.topClear = 0, this.onView});

  /// The note's words. Changed from outside while the page is open, the editor is brought to them.
  final String text;

  /// Every change to the words, as they are typed.
  final ValueChanged<String> onChange;

  /// A link tapped in the note; none leaves a tap to the caret.
  final void Function(String url)? onOpenLink;

  final String placeholder;
  final bool readOnly;

  /// How much of the page's top something drawn over it covers: the first line starts below it.
  final double topClear;

  /// The editor's view, once there is one (for a test, or a screen's own controls).
  final ValueChanged<EditorView>? onView;

  @override
  State<NotePage> createState() => NotePageState();
}

class NotePageState extends State<NotePage> {
  final EditorController _controller = EditorController();
  final ScrollController _scroll = ScrollController();
  EditorView? _view;

  /// The view, once the editor has made it.
  EditorView? get view => _view;

  /// The same each build: another list would be another editor (NoteEditorHost).
  late final List<Extension> _extensions = <Extension>[
    editorInput(),
    markExtensions(marks),
    itemExtensions(),
    drawnTables(),
    shortLinks(onOpen: widget.onOpenLink),
  ];

  /// What the editor was opened with: changes after are put in as changes ([didUpdateWidget]), never as a new value.
  late final String _opened = widget.text;

  @override
  void didUpdateWidget(NotePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final view = _view;
    if (view == null) return;
    final doc = view.state.doc.toString();
    if (doc == widget.text) return;
    view.dispatch(TransactionSpec(changes: leastChange(doc, widget.text), userEvent: 'sync'));
  }

  /// The one change that turns [from] into [to]: what lies between the start and the end they have alike.
  static ChangeSpec leastChange(String from, String to) {
    var start = 0;
    while (start < from.length && start < to.length && from.codeUnitAt(start) == to.codeUnitAt(start)) {
      start++;
    }
    var endFrom = from.length, endTo = to.length;
    while (endFrom > start && endTo > start && from.codeUnitAt(endFrom - 1) == to.codeUnitAt(endTo - 1)) {
      endFrom--;
      endTo--;
    }
    return ChangeSpec(from: start, to: endFrom, insert: to.substring(start, endTo));
  }

  void _adopt(EditorView view) {
    if (!mounted) return;
    setState(() => _view = view);
    widget.onView?.call(view);
    // Words that changed between the editor being made and its view being told.
    if (view.state.doc.toString() != widget.text) view.dispatch(TransactionSpec(changes: leastChange(view.state.doc.toString(), widget.text), userEvent: 'sync'));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final media = MediaQuery.of(context);
    final keyboardUp = media.viewInsets.bottom > 0;
    final wide = media.size.width >= 600;
    final view = _view;
    final formatting = view != null && !widget.readOnly;
    final spec = NoteEditorSpec(
      value: _opened,
      onChange: widget.onChange,
      onView: _adopt,
      readOnly: widget.readOnly,
      placeholder: widget.placeholder,
      headClear: widget.topClear,
      footClear: keyboardUp && formatting ? formatBarHeight : 0,
    );
    return Stack(children: <Widget>[
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Expanded(
          child: CustomScrollView(
            controller: _scroll,
            slivers: <Widget>[
              SliverToBoxAdapter(child: SizedBox(height: widget.topClear + t.space(3))),
              NoteEditorHost(
                spec: spec,
                formats: marks,
                extensions: _extensions,
                draw: (context, view, env) => Editor(view: view, controller: _controller, env: env, footClear: spec.footClear, headerInset: widget.topClear, fill: true),
              ),
            ],
          ),
        ),
        // On a phone, the Format bar just above the keyboard while it is up.
        if (formatting && keyboardUp && !wide) FormatBar(key: FormatBar.stripKey, view: view, look: FormatBarLook.strip),
      ]),
      // On a wide window with no keyboard up, a pill at the page's foot.
      if (formatting && !keyboardUp && wide)
        PositionedDirectional(
          end: t.space(4),
          bottom: media.padding.bottom + t.space(4),
          child: FormatBar(key: FormatBar.pillKey, view: view, look: FormatBarLook.pill),
        ),
    ]);
  }
}
