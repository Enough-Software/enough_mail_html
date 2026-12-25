Generate html code from any email mime message for displaying it.
 
## Usage
The `enough_mail_html` package defines the `transformToHtml()` extension method on `MimeMessage` of the [enough_mail](https://pub.dev/packages/enough_mail) package.

This method will always generate HTML, specifically also for plain text or empty messages.
You can define your custom processors
* for converting a plain text message into HTML,
* for adapting the HTML message,
* for handling inline attachments.

A simple usage example:

```dart
import 'package:enough_mail/enough_mail.dart';
import 'package:enough_mail_html/enough_mail_html.dart';

String generateHtml(MimeMessage mimeMessage) {
  return mimeMessage.transformToHtml(
        blockExternalImages: false, 
        emptyMessageText: 'Nothing here, move on!',
  );
}

String generatePlainText(String htmlText) {
  return HtmlToPlainTextConverter.convert(htmlText);
}
```

More examples:
```dart
import 'package:enough_mail/enough_mail.dart';
import 'package:enough_mail_html/enough_mail_html.dart';
import 'package:html/dom.dart';

String simpleTransformExample(MimeMessage mimeMessage) {
  return mimeMessage.transformToHtml();
}

String configureImageBlockingOrEmptyMessage(MimeMessage mimeMessage) {
  return mimeMessage.transformToHtml(
      blockExternalImages: true, emptyMessageText: 'Nothing here, move on!');
}

String playYourself(MimeMessage mimeMessage) {
  final cfg = TransformConfiguration.create(
      blockExternalImages: true,
      emptyMessageText: 'Nothing here, move on!',
      customDomTransformers: [StyleTextDomTransformer()],
      customValues: {'textStyle': 'font-size:10px;font-family:verdana;'},
  );
  return mimeMessage.transformToHtml(transformConfiguration: cfg);
}

class StyleTextDomTransformer extends DomTransformer {
  @override
  void process(Document document, MimeMessage message,
      TransformConfiguration configuration) {
    final paragraphs = document.getElementsByTagName('p');
    for (final paragraph in paragraphs) {
      paragraph.attributes['style'] = configuration.customValues['textStyle'];
    }
  }
}

```

## Rendering untrusted email

The default transformations remove scripts, inline event handlers, `javascript:`
URLs in common URL attributes, and active elements such as iframes and forms.
Full HTML documents also include a Content Security Policy that blocks scripts,
embedded frames and objects, and form submissions in browsers that enforce it.
The policy is not included in body-only HTML output. This is not a full HTML
sanitizer; keep JavaScript disabled when displaying untrusted email in a
WebView. Custom transformers can change or bypass these protections.

With `blockExternalImages: true`, the renderer removes external image source
attributes, including responsive image candidates and video posters. In full
HTML output, the policy also blocks external CSS image loads while allowing
embedded images. If you embed body-only HTML, apply an equivalent
`img-src data:` policy in the host document; the fragment cannot enforce it.
Image blocking is not a general block on network requests.

## Installation
Add this dependency your `pubspec.yaml` file:

```
dependencies:
  enough_mail_html: ^2.0.0
```
The latest version or `enough_mail_html` is [![enough_mail_html version](https://img.shields.io/pub/v/enough_mail_html.svg)](https://pub.dartlang.org/packages/enough_mail_html).

Note: you might need to set a dependency override for the xml package:
```
dependency_overrides:
  xml: ^6.0.1
```

## Features and bugs

Please file feature requests and bugs at the [issue tracker][tracker].

[tracker]: https://github.com/enough-software/enough_mail_html/issues

## License

Licensed under the commercial friendly [Mozilla Public License 2.0](LICENSE).