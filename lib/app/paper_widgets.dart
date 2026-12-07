import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';

export 'theme/app_theme.dart' show gap, smallGap;

class Heading extends StatelessWidget {
  final String text;
  const Heading(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: script.copyWith(fontSize: 32, fontWeight: FontWeight.w600),
  );
}

class Section extends StatelessWidget {
  final String text;
  const Section(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.bold,
        color: ink,
      ),
    ),
  );
}

class Paper extends StatelessWidget {
  final Widget child;
  final Color color;
  const Paper(this.child, {super.key, this.color = sheet});
  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: line),
    ),
    child: SizedBox(
      width: double.infinity,
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  );
}

class PageBody extends StatelessWidget {
  final List<Widget> children;
  final bool eager;
  const PageBody(this.children, {super.key, this.eager = false});
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: eager
            ? SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: children,
              ),
      ),
    ),
  );
}

class PaperPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const PaperPage(this.title, this.children, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: PageBody(children),
  );
}

class Entry extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback onTap;
  const Entry(this.icon, this.title, this.onTap, {super.key, this.detail});
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    leading: Icon(icon, color: clay),
    title: Text(title),
    subtitle: detail == null ? null : Text(detail!),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

Future<T?> open<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// Centered popup dialog (popup in the middle of the screen).
Future<T?> openDialog<T>(BuildContext context, Widget page) =>
    showDialog<T>(
      context: context,
      barrierDismissible: true,
      builder: (_) => page,
    );

/// Modal bottom sheet variant.
Future<T?> openSheet<T>(BuildContext context, Widget page) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => page,
    );
Future<bool> confirm(BuildContext c, String title, String detail) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    ) ??
    false;
Future<String?> editText(
  BuildContext c,
  String title, {
  String initial = '',
  int lines = 1,
}) => showDialog<String>(
  context: c,
  builder: (_) => _Editor(title, initial, lines),
);

class _Editor extends StatefulWidget {
  final String title, initial;
  final int lines;
  const _Editor(this.title, this.initial, this.lines);
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late String value = widget.initial;
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: TextFormField(
      initialValue: value,
      autofocus: true,
      minLines: widget.lines,
      maxLines: widget.lines,
      maxLength: widget.lines == 1 ? 80 : 2000,
      onChanged: (v) => setState(() => value = v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: value.trim().isEmpty
            ? null
            : () => Navigator.pop(context, value.trim()),
        child: const Text('Simpan'),
      ),
    ],
  );
}
