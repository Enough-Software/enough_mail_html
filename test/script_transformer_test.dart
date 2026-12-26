import 'package:enough_mail/enough_mail.dart';
import 'package:enough_mail_html/enough_mail_html.dart';
import 'package:html/dom.dart';
import 'package:test/test.dart';

Document renderEmail(String html) =>
    Document.html(_buildEmail(html).transformToHtml());

MimeMessage _buildEmail(String html) {
  final builder = MessageBuilder.prepareMultipartAlternativeMessage(
    plainText: 'fallback',
    htmlText: html,
  )..from = [const MailAddress('Sender', 'sender@example.com')];
  return builder.buildMimeMessage();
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

  test('removes load handlers from inline SVG while preserving markup', () {
    final document = renderEmail('''
<svg onload="" viewBox="0 0 10 10"><circle cx="5" cy="5" r="3"/></svg>
''');

    final svg = document.querySelector('svg')!;
    expect(svg.attributes, isNot(contains('onload')));
    expect(svg.attributes['viewBox'], '0 0 10 10');
    expect(svg.querySelector('circle'), isNotNull);
  });

  test('drops SVG animate and set in full and body-only HTML', () {
    final message = _buildEmail('''
<svg viewBox="0 0 10 10">
  <a href="https://example.com">
    <circle cx="5" cy="5" r="3">
      <animate attributeName="opacity" values="0;1" dur="1s"/>
      <set attributeName="fill" to="blue"/>
    </circle>
  </a>
</svg>
''');

    for (final html in [
      message.transformToHtml(),
      message.transformToBodyInnerHtml(),
    ]) {
      final svg = Document.html(html).querySelector('svg')!;
      expect(svg.querySelectorAll('animate, set'), isEmpty);
      expect(svg.querySelector('circle')!.attributes['r'], '3');
      expect(svg.querySelector('a')!.attributes['href'], 'https://example.com');
    }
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

  test('strips data navigation links without removing link text', () {
    final document = renderEmail('<a href="data:text/plain,invoice">link</a>');

    final link = document.querySelector('a')!;
    expect(link.attributes, isNot(contains('href')));
    expect(link.text, 'link');
  });

  test('drops active elements while preserving adjacent message content', () {
    final document = renderEmail('''
<script></script>
<p>Before</p>
<iframe src="about:blank"></iframe>
<iframe srcdoc="&lt;p&gt;Nested document&lt;/p&gt;"></iframe>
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

  test(
    'places the active-content policy before sender-provided head content',
    () {
      final document = renderEmail('''
<html><head><title>Invoice</title></head><body><p>Invoice</p></body></html>
''');

      final policy = document.head!.children.first;
      expect(policy.localName, 'meta');
      expect(policy.attributes['http-equiv'], 'Content-Security-Policy');
      expect(policy.attributes['content']!.split('; '), [
        "script-src 'none'",
        "object-src 'none'",
        "frame-src 'none'",
        "form-action 'none'",
      ]);
      expect(document.querySelector('title')!.text, 'Invoice');
      expect(document.querySelector('p')!.text, 'Invoice');
    },
  );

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
