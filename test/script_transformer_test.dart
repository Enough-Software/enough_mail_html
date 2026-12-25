import 'package:enough_mail/enough_mail.dart';
import 'package:enough_mail_html/enough_mail_html.dart';
import 'package:html/dom.dart';
import 'package:test/test.dart';

Document renderEmail(String html) {
  final builder = MessageBuilder.prepareMultipartAlternativeMessage(
    plainText: 'fallback',
    htmlText: html,
  )..from = [const MailAddress('Sender', 'sender@example.com')];
  return Document.html(builder.buildMimeMessage().transformToHtml());
}

void main() {
  test('removes event handlers from the document and its contents', () {
    final document = renderEmail('''
<html onload=""><body ONLOAD="">
  <a id="link" href="https://example.com" OnClick="">link</a>
  <img src="https://example.com/image.png" onerror="" alt="An image">
</body></html>
''');

    for (final element in document.querySelectorAll('*')) {
      expect(
        element.attributes.keys.map((key) => key.toString()),
        everyElement(isNot(startsWith('on'))),
      );
    }
    expect(document.querySelector('#link')!.text, 'link');
    expect(
      document.querySelector('img')!.attributes,
      containsPair('alt', 'An image'),
    );
  });

  test('removes JavaScript URL attributes without removing their elements', () {
    final document = renderEmail('''
<a id="link" href="javascript:">link</a>
<a id="mixed" href=" &#x01;JaVa&#x09;ScRiPt&colon;">mixed</a>
<img src="javascript:">
<svg><a xlink:href="javascript:"><text>link</text></a></svg>
''');

    expect(document.querySelector('#link')!.attributes['href'], isNull);
    expect(document.querySelector('#mixed')!.attributes['href'], isNull);
    expect(document.querySelector('img')!.attributes['src'], isNull);
    expect(
      document
          .querySelector('svg a')!
          .attributes
          .keys
          .map((key) => key.toString()),
      isNot(contains('xlink:href')),
    );
  });

  test('drops active elements while preserving adjacent message content', () {
    final document = renderEmail('''
<script></script>
<p>Before</p>
<iframe src="about:blank"></iframe>
<object></object>
<embed>
<form><input></form>
<p>After</p>
''');

    expect(
      document.querySelectorAll('script, iframe, object, embed, form, input'),
      isEmpty,
    );
    expect(document.querySelectorAll('p').map((element) => element.text), [
      'Before',
      'After',
    ]);
  });

  test('preserves ordinary URLs and formatting in email', () {
    final document = renderEmail('''
<p style="color: red">Message</p>
<a href="https://example.com/?next=javascript:">web</a>
<a href="mailto:someone@example.com">mail</a>
<a href="#section">fragment</a>
<img src="cid:image" alt="inline image">
<img src="https://example.com/image.png" alt="remote image">
''');

    expect(
      document.querySelectorAll('a').map((link) => link.attributes['href']),
      [
        'https://example.com/?next=javascript:',
        'mailto:someone@example.com',
        '#section',
      ],
    );
    expect(
      document.querySelectorAll('img').map((image) => image.attributes['src']),
      ['cid:image', 'https://example.com/image.png'],
    );
    expect(
      document.querySelector('p')!.attributes['style'],
      contains('color: red'),
    );
  });
}
