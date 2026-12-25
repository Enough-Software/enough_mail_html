import 'package:enough_mail/enough_mail.dart';
import 'package:html/dom.dart';

import '../enough_mail_html_base.dart';

/// Removes common sources of active content from a DOM.
///
/// This is not a general-purpose HTML sanitizer.
class RemoveScriptTransformer extends DomTransformer {
  /// Creates a new script removing transformer.
  const RemoveScriptTransformer();

  static const _blockedElements = {
    'applet',
    'embed',
    'form',
    'frame',
    'iframe',
    'object',
    'script',
  };

  static const _urlAttributes = {
    'action',
    'background',
    'cite',
    'data',
    'formaction',
    'href',
    'longdesc',
    'manifest',
    'poster',
    'profile',
    'src',
    'usemap',
    'xlink:href',
  };

  static final _urlWhitespace = RegExp(r'[\t\n\r]');
  static final _javascriptScheme = RegExp(
    r'^[\x00-\x20]*javascript:',
    caseSensitive: false,
  );
  @override
  void process(
    Document document,
    MimeMessage message,
    TransformConfiguration configuration,
  ) {
    for (final element in document.querySelectorAll('*')) {
      if (_blockedElements.contains(element.localName?.toLowerCase())) {
        element.remove();
        continue;
      }
      element.attributes.removeWhere((key, value) {
        final name = key.toString().toLowerCase();
        return name.startsWith('on') ||
            (_urlAttributes.contains(name) &&
                // Browsers discard ASCII tabs and newlines when parsing URLs.
                _javascriptScheme.hasMatch(
                  value.replaceAll(_urlWhitespace, ''),
                ));
      });
    }
  }
}
