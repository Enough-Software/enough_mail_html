import 'package:enough_mail/enough_mail.dart';
import 'package:enough_mail_html/enough_mail_html.dart';
import 'package:html/dom.dart';
import 'package:test/test.dart';

const _inlineImage =
    'data:image/png;base64,'
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a'
    '/WQAAAAASUVORK5CYII=';

MimeMessage _message() {
  final builder = MessageBuilder.prepareMultipartAlternativeMessage(
    plainText: 'fallback',
    htmlText:
        '''
<html><head><style>.art { background-image: url(https://example.test/a.png); }</style></head>
<body>
  <picture>
    <source srcset="https://example.test/b.png 2x">
    <img id="remote" src="http://example.test/c.png" srcset="https://example.test/d.png 1x">
  </picture>
  <img id="relative" src="/image.png">
  <img id="scheme-relative" src="//example.test/e.png">
  <img id="embedded" src="$_inlineImage" srcset="https://example.test/f.png 2x">
  <video id="video" poster="https://example.test/poster.png"></video>
  <video id="embedded-poster" poster="$_inlineImage"></video>
  <div class="art" style="background-image: url(https://example.test/g.png)">Message</div>
</body></html>
''',
  )..from = [const MailAddress('Sender', 'sender@example.test')];
  return builder.buildMimeMessage();
}

void main() {
  test('blocks external image attributes and CSS image loads', () {
    final document = Document.html(
      _message().transformToHtml(blockExternalImages: true),
    );
    final policy = document.head!.children.first;
    expect(policy.attributes['http-equiv'], 'Content-Security-Policy');
    expect(
      policy.attributes['content']!.split('; '),
      contains('img-src data:'),
    );
    expect(document.querySelectorAll('[srcset]'), isEmpty);
    expect(
      document.querySelectorAll(
        '#remote[src], #relative[src], #scheme-relative[src], #video[poster]',
      ),
      isEmpty,
    );
    expect(
      document.querySelector('#embedded')!.attributes['src']?.trim(),
      _inlineImage,
    );
    expect(
      document.querySelector('#embedded-poster')!.attributes['poster']?.trim(),
      _inlineImage,
    );
    // Both stylesheets and inline styles are retained; the browser enforces
    // img-src for their image requests.
    expect(document.querySelector('style')!.text, contains('background-image'));
    expect(
      document.querySelector('.art')!.attributes['style'],
      contains('background-image'),
    );
  });

  test('image sources remain available when image blocking is off', () {
    final document = Document.html(_message().transformToHtml());
    expect(
      document.head!.children.first.attributes['content'],
      isNot(contains('img-src')),
    );
    expect(
      document.querySelector('#remote')!.attributes['src'],
      'https://example.test/c.png',
    );
    expect(
      document.querySelector('#remote')!.attributes['srcset'],
      'https://example.test/d.png 1x',
    );
    expect(
      document.querySelector('source')!.attributes['srcset'],
      'https://example.test/b.png 2x',
    );
    expect(
      document.querySelector('#video')!.attributes['poster'],
      'https://example.test/poster.png',
    );
  });
}
