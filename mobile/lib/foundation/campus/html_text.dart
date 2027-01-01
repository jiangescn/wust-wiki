import 'package:html/dom.dart';

String campusElementText(Element node) =>
    node.text.replaceAll(RegExp(r'\s+'), ' ').trim();

List<String> campusParagraphs(Node root) {
  final buffer = StringBuffer();
  void visit(Node node) {
    if (node is Text) {
      buffer.write(node.text.replaceAll(RegExp(r'\s+'), ' '));
      return;
    }
    if (node is! Element) return;
    final tag = node.localName;
    if ([
      'script',
      'style',
      'noscript',
      'iframe',
      'svg',
      'canvas',
      'form',
      'input',
      'button',
      'object',
      'embed',
    ].contains(tag))
      return;
    if (tag == 'br') {
      buffer.writeln();
      return;
    }
    if (tag == 'tr') {
      buffer.writeln();
      buffer.writeln(
        node.children
            .where((n) => ['th', 'td'].contains(n.localName))
            .map(campusElementText)
            .join('\t'),
      );
      return;
    }
    final block = [
      'div',
      'p',
      'section',
      'article',
      'li',
      'ul',
      'ol',
      'h1',
      'h2',
      'h3',
      'h4',
      'h5',
      'h6',
      'blockquote',
      'table',
    ].contains(tag);
    if (block) buffer.writeln();
    for (final child in node.nodes) {
      visit(child);
    }
    if (block) buffer.writeln();
  }

  visit(root);
  return buffer
      .toString()
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
}
