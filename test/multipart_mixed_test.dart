import 'package:enough_mail/enough_mail.dart';
import 'package:enough_mail_html/enough_mail_html.dart';
import 'package:html/dom.dart';
import 'package:test/test.dart';

void main() {
  group('multipart/mixed rendering', () {
    test('keeps plain text and inline images in MIME order', () {
      final message = _message([
        _image('first.png'),
        _plain('Opening <text>'),
        _image('middle.png'),
        _plain('Closing text'),
        _image('last.png'),
      ]);

      final document = message.transformToDocument();
      expect(_bodyOrder(document), [
        '[first.png]',
        'Opening <text>',
        '[middle.png]',
        'Closing text',
        '[last.png]',
      ]);
      expect(document.querySelectorAll('a').map((a) => a.attributes['href']), [
        'fetch://1',
        'fetch://3',
        'fetch://5',
      ]);
    });

    test('renders both HTML and plain siblings, but not attachments', () {
      final message = _message([
        _part('text/html', '<p><b>HTML opening</b></p>'),
        _image('inline.png'),
        _part('text/plain', 'Attached text', [
          'Content-Disposition: attachment; filename="attached.txt"',
        ]),
        _image('attached.png', disposition: 'attachment'),
        _plain('Plain middle'),
        _part('text/html', '<p>HTML closing</p>'),
      ]);

      final document = message.transformToDocument();
      expect(_bodyOrder(document), [
        'HTML opening',
        '[inline.png]',
        'Plain middle',
        'HTML closing',
      ]);
      expect(document.querySelector('b')?.text, 'HTML opening');
    });

    test('selects one alternative without moving neighboring parts', () {
      final message = _message([
        _plain('Opening'),
        _multipart('alternative', 'alt', [
          _plain('Plain alternative'),
          _multipart('related', 'html-alt', [
            _part('text/html', '<b>HTML alternative</b>'),
            _image('html-only.png'),
          ]),
        ]),
        _image('photo.png'),
        _plain('Closing'),
      ]);

      expect(_bodyOrder(message.transformToDocument()), [
        'Opening',
        'HTML alternative',
        '[html-only.png]',
        '[photo.png]',
        'Closing',
      ]);
      expect(_bodyOrder(message.transformToDocument(preferPlainText: true)), [
        'Opening',
        'Plain alternative',
        '[photo.png]',
        'Closing',
      ]);
    });

    test(
      'converts an HTML-only sibling in place when plain text is preferred',
      () {
        final message = _message([
          _plain('Opening'),
          _image('photo.png'),
          _part('text/html', '<b>HTML closing</b>'),
        ]);

        final document = message.transformToDocument(preferPlainText: true);
        expect(_bodyOrder(document), [
          'Opening',
          '[photo.png]',
          'HTML closing',
        ]);
        expect(document.querySelector('b'), isNull);
      },
    );

    test('renders a CID image only where the HTML references it', () {
      final message = _message([
        _image('referenced.png', cid: 'photo@example.test'),
        _plain('Opening'),
        _multipart('related', 'related', [
          _part(
            'text/html',
            '<p>Before reference</p>'
                '<img src="cid:photo@example.test" alt="reference">'
                '<p>After reference</p>'
                '<img src="cid:related@example.test" alt="related reference">',
          ),
          _image('related.png', cid: 'related@example.test'),
        ]),
        _image('unreferenced.png'),
        _plain('Closing'),
      ]);

      final document = message.transformToDocument(blockExternalImages: true);
      expect(_bodyOrder(document), [
        'Opening',
        'Before reference',
        '[reference]',
        'After reference',
        '[related reference]',
        '[unreferenced.png]',
        'Closing',
      ]);
      expect(
        document.querySelector('img')?.attributes['src'],
        startsWith('data:image/png;base64,'),
      );
    });

    test('retains the positions of parts in a nested mixed branch', () {
      final message = _message([
        _plain('Opening'),
        _multipart('mixed', 'nested', [
          _image('nested.png'),
          _plain('Nested text'),
        ]),
        _plain('Closing'),
      ]);

      final document = message.transformToDocument();
      expect(_bodyOrder(document), [
        'Opening',
        '[nested.png]',
        'Nested text',
        'Closing',
      ]);
      expect(document.querySelector('a')?.attributes['href'], 'fetch://2.1');
    });

    test('renders images in a mixed message without a text body', () {
      final message = _message([_image('one.png'), _image('two.png')]);

      expect(_bodyOrder(message.transformToDocument()), [
        '[one.png]',
        '[two.png]',
      ]);
    });
  });
}

MimeMessage _message(List<String> parts) => MimeMessage.parseFromText(
  'MIME-Version: 1.0\r\n${_multipart('mixed', 'outer', parts)}',
);

String _multipart(String subtype, String boundary, List<String> parts) => [
  'Content-Type: multipart/$subtype; boundary="$boundary"',
  '',
  for (final part in parts) ...['--$boundary', part],
  '--$boundary--',
  '',
].join('\r\n');

String _plain(String text) => _part('text/plain', text);

String _part(String type, String body, [List<String> headers = const []]) =>
    ['Content-Type: $type', ...headers, '', body].join('\r\n');

String _image(String name, {String disposition = 'inline', String? cid}) =>
    _part(
      'image/png',
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a'
          '/WQAAAAASUVORK5CYII=',
      [
        'Content-Transfer-Encoding: base64',
        'Content-Disposition: $disposition; filename="$name"',
        if (cid != null) 'Content-ID: <$cid>',
      ],
    );

List<String> _bodyOrder(Document document) {
  final order = <String>[];
  void visit(Node node) {
    if (node is Text && node.text.trim().isNotEmpty) {
      order.add(node.text.trim());
    } else if (node is Element && node.localName == 'img') {
      order.add('[${node.attributes['alt']}]');
    }
    node.nodes.forEach(visit);
  }

  visit(document.body!);
  return order;
}
