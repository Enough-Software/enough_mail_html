import 'package:enough_mail/enough_mail.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;

import 'converter.dart';
import 'dom/dark_mode_transformer.dart';
import 'dom/image_transformers.dart';
import 'dom/link_transformers.dart';
import 'dom/meta_transformers.dart';
import 'dom/script_transformers.dart';
import 'dom/width_transformers.dart';
import 'text/convert_tags_text_transformer.dart';
import 'text/linebreak_text_transformer.dart';
import 'text/links_text_transformer.dart';
import 'text/merge_image_text_transformer.dart';

/// Contains the configuration for all transformations.
class TransformConfiguration {
  /// Creates a new transform configuration
  ///
  /// Compare [TransformConfiguration.create] to have an easier to use
  /// building function.
  const TransformConfiguration({
    required this.domTransformers,
    required this.textTransformers,
    this.maxImageWidth,
    this.blockExternalImages = false,
    this.preferPlainText = false,
    this.enableDarkMode = false,
    this.emptyMessageText = standardEmptyMessageText,
    this.plainTextHtmlTemplate = standardPlainTextHtmlTemplate,
    this.attributeWidthMax = standardAttributeMaxWidth,
    this.customValues,
  });

  /// Provides an easy option to customize a configuration.
  ///
  /// Any specified [customDomTransformers] or [customTextTransformers]
  /// are being appended to the standard transformers.
  factory TransformConfiguration.create({
    bool blockExternalImages = false,
    bool enableDarkMode = false,
    bool preferPlainText = false,
    String? emptyMessageText,
    int? maxImageWidth = standardMaxImageWidth,
    String plainTextHtmlTemplate = standardPlainTextHtmlTemplate,
    List<DomTransformer>? customDomTransformers,
    List<TextTransformer>? customTextTransformers,
    int attributeWidthMax = standardAttributeMaxWidth,
    Map<String, dynamic>? customValues,
  }) {
    final domTransformers = (customDomTransformers != null)
        ? [...standardDomTransformers, ...customDomTransformers]
        : [...standardDomTransformers];
    final textTransformers = (customTextTransformers != null)
        ? [...standardTextTransformers, ...customTextTransformers]
        : standardTextTransformers;
    final effectiveMaxImageWidth = maxImageWidth ?? standardMaxImageWidth;

    return TransformConfiguration(
      blockExternalImages: blockExternalImages,
      preferPlainText: preferPlainText,
      enableDarkMode: enableDarkMode,
      emptyMessageText: emptyMessageText ?? standardEmptyMessageText,
      maxImageWidth: effectiveMaxImageWidth,
      domTransformers: domTransformers,
      textTransformers: textTransformers,
      plainTextHtmlTemplate: plainTextHtmlTemplate,
      attributeWidthMax: attributeWidthMax,
      customValues: customValues,
    );
  }

  /// Should the plain text be used instead of the HTML text?
  final bool preferPlainText;

  /// Should external images be blocked?
  final bool blockExternalImages;

  /// Should a dark mode be enabled?
  /// This might be required for devices with older browser versions
  final bool enableDarkMode;

  /// The text that should be displayed in an otherwise empty message.
  final String emptyMessageText;

  /// The template for converting a plain text message into a HTML document.
  ///
  /// Requires to have the string `{text}` into which the plain
  /// text message is pasted, e.g. `<p>{text}</p>`.
  final String plainTextHtmlTemplate;

  /// The maximum width for embedded images.
  /// It make sense to limit this to reduce the generated HTML size.
  final int? maxImageWidth;

  /// The list of DOM transformers being used
  final List<DomTransformer> domTransformers;

  /// The list of text transformers that are used
  /// before a plain text message without HTML part is converted into HTML
  final List<TextTransformer> textTransformers;

  /// The maximum value for width attributes, defaults to 300.
  final int attributeWidthMax;

  /// Optional custom values, `null` unless specified.
  final Map<String, dynamic>? customValues;

  /// Provides easy access to a standard configuration
  /// that does not block external images.
  static const TransformConfiguration standardConfiguration =
      TransformConfiguration(
        blockExternalImages: false,
        preferPlainText: false,
        enableDarkMode: false,
        emptyMessageText: standardEmptyMessageText,
        maxImageWidth: standardMaxImageWidth,
        domTransformers: standardDomTransformers,
        textTransformers: standardTextTransformers,
        plainTextHtmlTemplate: standardPlainTextHtmlTemplate,
        attributeWidthMax: standardAttributeMaxWidth,
      );

  /// The standard maximum image width is `null`, ie not restricted.
  static const int? standardMaxImageWidth = null;

  /// Embeds the plain text in a paragraph
  /// `<p>{text}</p>`
  static const String standardPlainTextHtmlTemplate =
      '<html><head>'
      '<meta name="viewport" content="width=device-width, initial-scale=1.0,maximum-scale=5.0, minimum-scale=0.5"</meta>'
      '<style> * {word-wrap: break-word; word-break: break-word;}</style>'
      '</head><body>'
      '<p>{text}</p>'
      '</body></html>';

  /// Default (English) empty message text
  static const String standardEmptyMessageText =
      'This message has no contents.';

  /// The standard maximum width for attributes is 300.
  static const int standardAttributeMaxWidth = 300;

  /// The list of default DOM transformers
  static const List<DomTransformer> standardDomTransformers = [
    ViewPortTransformer(),
    ContentSecurityPolicyTransformer(),
    RemoveScriptTransformer(),
    ImageTransformer(),
    EnsureRelationNoreferrerTransformer(),
    DarkModeTransformer(),
    WidthTransformer(),
  ];

  /// The list of default text transformers
  static const List<TextTransformer> standardTextTransformers = [
    ConvertTagsTextTransformer(),
    MergeAttachedImageTextTransformer(),
    LinksTextTransformer(),
    LineBreakTextTransformer(),
  ];
}

/// Transforms the HTML DOM.
abstract class DomTransformer {
  /// Creates a new DOM transformer
  const DomTransformer();

  /// Transforms the [document] of the [message] using [configuration].
  ///
  /// All changes will be visible to subsequent transformers.
  void process(
    Document document,
    MimeMessage message,
    TransformConfiguration configuration,
  );

  /// Adds a HEAD element if necessary
  void ensureDocumentHeadIsAvailable(Document document) {
    if (document.head == null) {
      document.children.insert(0, Element.html('<head></head>'));
    }
  }
}

// An ordered text or inline image leaf of a multipart/mixed message.
typedef _MixedPart = ({String fetchId, String? text, bool isHtml});

/// Transforms MIME messages
class MimeMessageTransformer {
  /// Creates a new mime message transformer
  MimeMessageTransformer(this.configuration);

  /// The configuration used for the transformation
  final TransformConfiguration configuration;

  /// Transforms the plain text [plainText] of the given [message].
  String transformPlainText(String plainText, MimeMessage message) {
    var output = plainText;
    for (final textTransformer in configuration.textTransformers) {
      output = textTransformer.transform(output, message, configuration);
    }
    return output;
  }

  /// Transforms the DOM [document] of the given [message].
  void transformDocument(Document document, MimeMessage message) {
    _transformDocument(document, message);
  }

  void _transformDocument(
    Document document,
    MimeMessage message, {
    Map<String, Node>? inlineImagePositions,
  }) {
    for (final domTransformer in configuration.domTransformers) {
      if (domTransformer is ImageTransformer && inlineImagePositions != null) {
        domTransformer.process(
          document,
          message,
          configuration,
          inlineImagePositions: inlineImagePositions,
        );
      } else {
        domTransformer.process(document, message, configuration);
      }
    }
    for (final position in inlineImagePositions?.values ?? const <Node>[]) {
      position.remove();
    }
  }

  /// Transforms the DOM or plain text of the given [message].
  Document toDocument(MimeMessage message) {
    if (message.mediaType.sub == MediaSubtype.multipartMixed &&
        message.parts?.isNotEmpty == true) {
      return _mixedDocument(message);
    }

    var html = configuration.preferPlainText
        ? null
        : message.decodeTextHtmlPart();
    if (html == null) {
      var textPart = message.decodeTextPlainPart();
      if (textPart == null && configuration.preferPlainText) {
        textPart = message.decodeTextHtmlPart();
        if (textPart != null) {
          textPart = Document.html(textPart).body?.innerHtml;
          if (textPart != null) {
            textPart = HtmlToPlainTextConverter.convert(textPart);
          }
        }
      }
      if (textPart == null) {
        if (message.hasInlineParts()) {
          textPart = '';
        } else {
          textPart = configuration.emptyMessageText;
        }
      } else {
        textPart = transformPlainText(textPart, message);
      }
      html = _wrapPlainText(textPart);
    } else {
      html = _prepareHtml(html);
    }
    final document = parse(html);
    transformDocument(document, message);
    return document;
  }

  String _wrapPlainText(String text) =>
      configuration.plainTextHtmlTemplate.replaceFirst('{text}', text);

  String _prepareHtml(String html) => configuration.enableDarkMode
      ? html
            .replaceAll('bgcolor="#FFFFFF"', '')
            .replaceAll('bgcolor="#ffffff"', '')
      : html;

  Document _mixedDocument(MimeMessage message) {
    final inlineImages = {
      for (final info in message.findContentInfo(
        disposition: ContentDisposition.inline,
      ))
        if (info.isImage) info.fetchId,
    };
    final parts = _mixedParts(message, '', inlineImages).toList();
    final positions = <String, Node>{};
    final bodyNodes = <Node>[];
    final htmlDocuments = <Document>[];
    Document? plainDocument;
    for (final part in parts) {
      final text = part.text;
      if (text == null) {
        // Defer insertion until the image transformer has seen every CID
        // reference, including those in later MIME parts.
        final position = Comment('inline image');
        positions[part.fetchId] = position;
        bodyNodes.add(position);
        continue;
      }
      final useHtml = part.isHtml && !configuration.preferPlainText;
      final Document partDocument;
      if (useHtml) {
        partDocument = parse(_prepareHtml(text));
        if (partDocument.body != null) {
          htmlDocuments.add(partDocument);
        }
      } else {
        final plainText = part.isHtml
            ? HtmlToPlainTextConverter.convert(
                parse(text).body?.innerHtml ?? '',
              )
            : text;
        partDocument = parse(
          _wrapPlainText(transformPlainText(plainText, message)),
        );
        if (partDocument.body != null) {
          plainDocument ??= partDocument;
        }
      }
      final body = partDocument.body;
      if (body != null) {
        bodyNodes.addAll(body.nodes);
      }
    }

    // Keep an HTML part's head and body attributes when possible, but put all
    // body nodes (including image positions) back in MIME order.
    final document =
        htmlDocuments.firstOrNull ??
        plainDocument ??
        parse(
          _wrapPlainText(parts.isEmpty ? configuration.emptyMessageText : ''),
        );
    for (final other in htmlDocuments.skip(1)) {
      document.head!.nodes.addAll(other.head!.nodes.toList());
    }
    if (parts.isNotEmpty) {
      final body = document.body;
      if (htmlDocuments.isNotEmpty || plainDocument != null) {
        body?.nodes.clear();
      }
      body?.nodes.addAll(bodyNodes);
    }
    _transformDocument(document, message, inlineImagePositions: positions);
    return document;
  }

  Iterable<_MixedPart> _mixedParts(
    MimePart part,
    String fetchId,
    Set<String> inlineImages,
  ) sync* {
    final mediaType = part.mediaType;
    if (mediaType.isMessage ||
        part.getHeaderContentDisposition()?.disposition ==
            ContentDisposition.attachment) {
      return;
    }
    final subtype = mediaType.sub;
    if (subtype == MediaSubtype.textPlain || subtype == MediaSubtype.textHtml) {
      final text = part.decodeContentText();
      if (text != null) {
        yield (
          fetchId: fetchId,
          text: text,
          isHtml: subtype == MediaSubtype.textHtml,
        );
      }
    } else if (inlineImages.contains(fetchId)) {
      yield (fetchId: fetchId, text: null, isHtml: false);
    } else if (mediaType.isMultipart) {
      final children = part.parts ?? const <MimePart>[];
      Iterable<_MixedPart> branch(int index) => _mixedParts(
        children[index],
        fetchId.isEmpty ? '${index + 1}' : '$fetchId.${index + 1}',
        inlineImages,
      );
      if (subtype == MediaSubtype.multipartAlternative) {
        final preferHtml = !configuration.preferPlainText;
        List<_MixedPart>? fallback;
        for (var index = 0; index < children.length; index++) {
          final alternative = branch(index).toList();
          final textParts = alternative.where((piece) => piece.text != null);
          if (textParts.any((piece) => piece.isHtml == preferHtml)) {
            yield* alternative;
            return;
          }
          if (alternative.isNotEmpty &&
              (fallback == null ||
                  (textParts.isNotEmpty &&
                      fallback.every((piece) => piece.text == null)))) {
            fallback = alternative;
          }
        }
        yield* fallback ?? const <_MixedPart>[];
      } else if (subtype == MediaSubtype.multipartRelated &&
          children.isNotEmpty) {
        final start = part.getHeaderContentType()?.parameters['start'];
        final root = start == null
            ? 0
            : children.indexWhere(
                (child) => child.getHeaderValue('Content-ID') == start,
              );
        final rootIndex = root < 0 ? 0 : root;
        yield* branch(rootIndex);
        // Related resources are not independent text bodies. Keep the existing
        // fallback of displaying unreferenced inline images after their body.
        for (var index = 0; index < children.length; index++) {
          if (index != rootIndex) {
            yield* branch(index).where((piece) => piece.text == null);
          }
        }
      } else {
        for (var index = 0; index < children.length; index++) {
          yield* branch(index);
        }
      }
    }
  }

  /// Retrieves the outer HTML of the message after transformation
  String toHtml(MimeMessage message) => toDocument(message).outerHtml;
}

/// Transforms plain text messages.
// ignore: one_member_abstracts
abstract class TextTransformer {
  /// Creates a new text transformer
  const TextTransformer();

  /// Transforms the given [text] of the [message] using the [configuration ]
  String transform(
    String text,
    MimeMessage message,
    TransformConfiguration configuration,
  );
}

/// Extends the MimeMessage with the [transformToHtml] method.
extension HtmlTransform on MimeMessage {
  /// Transforms this message to Document.
  ///
  /// Set [blockExternalImages] to `true` in case external images
  /// should be blocked.
  ///
  /// Set [preferPlainText] to `true` to use plain text instead of the
  /// HTML text.
  ///
  /// Set [enableDarkMode] to `true` to enforce dark mode on devices
  /// with older browsers.
  ///
  /// Optionally specify the [maxImageWidth] to set the maximum width for
  /// embedded images.
  ///
  /// Optionally specify the [emptyMessageText] for messages that contain no
  /// other content.
  ///
  /// Optionally specify the [transformConfiguration] to control all aspects
  /// of the transformation - in that case other parameters are ignored.
  Document transformToDocument({
    bool blockExternalImages = false,
    bool preferPlainText = false,
    bool enableDarkMode = false,
    int? maxImageWidth,
    String? emptyMessageText,
    TransformConfiguration? transformConfiguration,
  }) {
    transformConfiguration ??= TransformConfiguration.create(
      blockExternalImages: blockExternalImages,
      preferPlainText: preferPlainText,
      enableDarkMode: enableDarkMode,
      emptyMessageText: emptyMessageText,
      maxImageWidth: maxImageWidth,
    );
    final transformer = MimeMessageTransformer(transformConfiguration);
    return transformer.toDocument(this);
  }

  /// Transforms this message to HTML code.
  ///
  /// Set [blockExternalImages] to `true` in case external images
  /// should be blocked.
  ///
  /// Set [preferPlainText] to `true` to use plain text instead of the
  /// HTML text.
  ///
  /// Set [enableDarkMode] to `true` to enforce dark mode on devices with
  /// older browsers.
  ///
  /// Optionally specify the [maxImageWidth] to set the maximum width for
  /// embedded images.
  ///
  /// Optionally specify the [emptyMessageText] for messages that contain no
  /// other content.
  ///
  /// Optionally specify the [transformConfiguration] to control all aspects
  /// of the transformation - in that case other parameters are ignored.
  String transformToHtml({
    bool blockExternalImages = false,
    bool preferPlainText = false,
    bool enableDarkMode = false,
    int? maxImageWidth,
    String? emptyMessageText,
    TransformConfiguration? transformConfiguration,
  }) {
    final document = transformToDocument(
      blockExternalImages: blockExternalImages,
      preferPlainText: preferPlainText,
      enableDarkMode: enableDarkMode,
      maxImageWidth: maxImageWidth,
      emptyMessageText: emptyMessageText,
      transformConfiguration: transformConfiguration,
    );
    return document.outerHtml;
  }

  /// Transforms this message to the inner BODY HTML code.
  ///
  /// Set [blockExternalImages] to `true` in case external images should
  /// be blocked.
  ///
  /// Set [preferPlainText] to `true` to use plain text instead of the
  /// HTML text.
  ///
  /// Set [enableDarkMode] to `true` to enforce dark mode on devices with
  /// older browsers.
  ///
  /// Optionally specify the [maxImageWidth] to set the maximum width for
  /// embedded images.
  ///
  /// Optionally specify the [emptyMessageText] for messages that contain no
  /// other content.
  ///
  /// Optionally specify the [transformConfiguration] to control all aspects
  /// of the transformation - in that case other parameters are ignored.
  String transformToBodyInnerHtml({
    bool blockExternalImages = false,
    bool preferPlainText = false,
    bool enableDarkMode = false,
    int? maxImageWidth,
    String? emptyMessageText,
    TransformConfiguration? transformConfiguration,
  }) {
    final document = transformToDocument(
      blockExternalImages: blockExternalImages,
      preferPlainText: preferPlainText,
      enableDarkMode: enableDarkMode,
      maxImageWidth: maxImageWidth,
      emptyMessageText: emptyMessageText,
      transformConfiguration: transformConfiguration,
    );
    return document.body?.innerHtml ?? '';
  }

  /// Quotes the body of this message for editing HTML.
  ///
  /// Optionally specify the [quoteHeaderTemplate], defaults to
  /// `MailConventions.defaultReplyHeaderTemplate`, for forwarding you
  /// can use the `MailConventions.defaultForwardHeaderTemplate`.
  ///
  /// Set [blockExternalImages] to `true` in case external images
  /// should be blocked.
  ///
  /// Set [preferPlainText] to `true` to use plain text instead of the
  /// HTML text.
  ///
  /// Set [enableDarkMode] to `true` to enforce dark mode on devices
  /// with older browsers.
  ///
  /// Optionally specify the [maxImageWidth] to set the maximum width
  /// for embedded images.
  ///
  /// Optionally specify the [emptyMessageText] for messages that contain
  /// no other content.
  ///
  /// Optionally specify the [transformConfiguration] to control all aspects
  /// of the transformation - in that case other parameters are ignored.
  String quoteToHtml({
    String? quoteHeaderTemplate,
    bool preferPlainText = false,
    bool blockExternalImages = false,
    bool enableDarkMode = false,
    int? maxImageWidth,
    String? emptyMessageText,
    TransformConfiguration? transformConfiguration,
  }) {
    quoteHeaderTemplate ??= MailConventions.defaultReplyHeaderTemplate;
    final quoteHeader = MessageBuilder.fillTemplate(quoteHeaderTemplate, this)
        .replaceAll('&', '&amp;')
        .replaceAll('>', '&gt;')
        .replaceAll('<', '&lt;')
        .replaceAll('"', '&quot;')
        .replaceAll('\r\n', '<br/>');
    final document = transformToDocument(
      blockExternalImages: blockExternalImages,
      preferPlainText: preferPlainText,
      enableDarkMode: enableDarkMode,
      maxImageWidth: maxImageWidth,
      emptyMessageText: emptyMessageText,
      transformConfiguration: transformConfiguration,
    );
    return '<p><br/></p><blockquote>$quoteHeader<br/>${document.body?.innerHtml}</blockquote>';
  }
}
