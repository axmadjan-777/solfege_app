import 'package:markdown/markdown.dart' as md;

/// Only for display. Keep the original reply in storage and in Gemini's context.
String answerText(String source) {
  final document = md.Document(
    encodeHtml: false,
    extensionSet: md.ExtensionSet.gitHubFlavored,
  );
  final blocks = document.parse(source.replaceAll(r'\*', '*'));
  // An incomplete or incorrectly spaced bold span is literal Markdown text.
  return blocks
      .map(_plainText)
      .join('\n\n')
      .replaceAll(RegExp(r'\*{2,}'), '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

String _plainText(md.Node node) {
  if (node is! md.Element) return node.textContent;
  if (node.tag == 'br') return '\n';
  if (node.tag == 'img') return node.attributes['alt'] ?? '';

  final children = node.children ?? const <md.Node>[];
  final text = StringBuffer();
  for (final child in children) {
    if (text.isNotEmpty && child is md.Element) {
      if (node.tag == 'tr') {
        text.write('  ');
      } else if (_blocks.contains(child.tag)) {
        text.write('\n');
      }
    }
    text.write(_plainText(child));
  }
  final url = node.attributes['href'];
  if (url != null && url != text.toString()) text.write(' $url');
  return text.toString();
}

const _blocks = {'p', 'blockquote', 'ul', 'ol', 'li', 'tbody', 'tr', 'pre'};
