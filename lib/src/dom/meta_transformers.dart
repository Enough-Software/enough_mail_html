import 'package:enough_mail/enough_mail.dart';
import 'package:html/dom.dart';

import '../enough_mail_html_base.dart';

/// Adds a restrictive policy for active content in full HTML documents.
class ContentSecurityPolicyTransformer extends DomTransformer {
  /// Creates a transformer that adds a content security policy.
  const ContentSecurityPolicyTransformer();

  @override
  void process(
    Document document,
    MimeMessage message,
    TransformConfiguration configuration,
  ) {
    ensureDocumentHeadIsAvailable(document);
    // A meta CSP applies only after the browser encounters it. Put it before
    // any sender-supplied head content. An image source policy also covers
    // images loaded through CSS, without having to rewrite email styles.
    final imagePolicy = configuration.blockExternalImages
        ? '; img-src data:'
        : '';
    document.head?.nodes.insert(
      0,
      Element.tag('meta')
        ..attributes['http-equiv'] = 'Content-Security-Policy'
        ..attributes['content'] =
            "script-src 'none'; object-src 'none'; "
            "frame-src 'none'; form-action 'none'$imagePolicy",
    );
  }
}

/// Converts HTML meta definitions
class ViewPortTransformer extends DomTransformer {
  /// Creates a new transformer
  const ViewPortTransformer();

  static const String _viewPortContent =
      'width=device-width, initial-scale=1.0, '
      'maximum-scale=5.0, minimum-scale=0.5';
  static final Element _viewPortMetaElement =
      Element.html('<meta name="viewport" content="$_viewPortContent">');
  static final Element _contentTypeMetaElement = Element.html(
      '<meta http-equiv="Content-Type" content="text/html; charset=utf-8">');
  static final Element _wordWrapStyleElement = Element.html(
      '<style type="text/css">* {word-wrap: break-word; word-break: break-word;}</style>');

  @override
  void process(
    Document document,
    MimeMessage message,
    TransformConfiguration configuration,
  ) {
    final metaElements = document.getElementsByTagName('meta');
    var viewportNeedsToBeAdded = true;
    var contentTypeNeedsToBeAdded = true;
    for (final metaElement in metaElements) {
      if (metaElement.attributes['name'] == 'viewport') {
        viewportNeedsToBeAdded = false;
        metaElement.attributes['content'] = _viewPortContent;
      } else if (metaElement.attributes['charset'] != null) {
        metaElement.attributes['charset'] = 'utf-8';
      } else {
        final httpEquiv = metaElement.attributes['http-equiv'];
        if (httpEquiv != null && httpEquiv.toLowerCase() == 'content-type') {
          contentTypeNeedsToBeAdded = false;
          metaElement.attributes['content'] = 'text/html; charset=utf-8';
        }
      }
    }
    if (contentTypeNeedsToBeAdded) {
      ensureDocumentHeadIsAvailable(document);
      document.head?.append(_contentTypeMetaElement);
    }
    if (viewportNeedsToBeAdded) {
      ensureDocumentHeadIsAvailable(document);
      document.head?.append(_viewPortMetaElement);
    }
    // ensure long words like URLs are wrapped if necessary:
    document.head?.append(_wordWrapStyleElement);
  }
}
