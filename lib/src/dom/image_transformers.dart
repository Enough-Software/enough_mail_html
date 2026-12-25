import 'dart:convert';

import 'package:enough_mail/mime.dart';
import 'package:html/dom.dart';
import 'package:image/image.dart' as img;

import '../enough_mail_html_base.dart';

/// Resolves nested images
class ImageTransformer extends DomTransformer {
  /// Creates a new image transformer
  const ImageTransformer();

  static final _embeddedImage = RegExp(r'^data:image/', caseSensitive: false);

  @override
  void process(
    Document document,
    MimeMessage message,
    TransformConfiguration configuration, {
    Map<String, Node>? inlineImagePositions,
  }) {
    if (configuration.blockExternalImages) {
      _blockExternalImageAttributes(document);
    }
    final imageElements = document.getElementsByTagName('img');
    final usedParts = <MimePart>{};
    for (final imageElement in imageElements) {
      final src = imageElement.attributes['src'];
      if (src != null) {
        if (src.startsWith('cid:')) {
          var cid = src.substring('cid:'.length);
          if (!cid.startsWith('<')) {
            cid = '<$cid>';
          }
          final part = message.getPartWithContentId(cid);
          if (part != null) {
            usedParts.add(part);
            final contentType = part.getHeaderContentType()!;
            final data = toImageData(
              part,
              contentType.mediaType,
              configuration,
            );
            imageElement.attributes['src'] = data;
            final maxImageWidth = configuration.maxImageWidth;
            if (maxImageWidth != null &&
                imageElement.attributes['width'] != null &&
                imageElement.attributes['height'] != null) {
              final width = int.tryParse(imageElement.attributes['width']!);
              final height = int.tryParse(imageElement.attributes['height']!);
              if (width != null && width > maxImageWidth && height != null) {
                final factor = maxImageWidth / width;
                imageElement.attributes['width'] = maxImageWidth.toString();
                imageElement.attributes['height'] = (height * factor)
                    .floor()
                    .toString();
                final styleAttribute = imageElement.attributes['style'];
                if (styleAttribute != null &&
                    styleAttribute.contains('width')) {
                  imageElement.attributes.remove('style');
                }
              }
            }
            if (imageElement.parent?.localName != 'a') {
              final linkCid = Uri.encodeComponent(
                cid.substring(1, cid.length - 1),
              );
              final anchor = Element.html('<a href="cid://$linkCid"></a>')
                ..append(Element.html(imageElement.outerHtml));
              imageElement.replaceWith(anchor);
            }
          } else if (configuration.blockExternalImages) {
            imageElement.attributes.remove('src');
          }
        } else if (configuration.blockExternalImages) {
          if (!_embeddedImage.hasMatch(src)) {
            imageElement.attributes.remove('src');
          }
        } else if (src.startsWith('http:')) {
          // always at least enforce HTTPS images:
          final url = src.substring('http:'.length);
          imageElement.attributes['src'] = 'https:$url';
        }
      } // src != null
      final style = imageElement.attributes['style'];
      if (style == null) {
        imageElement.attributes['style'] = 'max-width: 100%;';
      } else if (!style.contains('max-width')) {
        imageElement.attributes['style'] = '$style max-width: 100%;';
      }
    }
    // Unreferenced images in mixed messages have explicit MIME positions.
    // Other messages keep the existing fallback of appending to the body.
    final inlineInfos = message.findContentInfo(
      disposition: ContentDisposition.inline,
    );
    for (final info in inlineInfos) {
      final position = inlineImagePositions?[info.fetchId];
      if (!info.isImage ||
          (inlineImagePositions != null && position?.parentNode == null)) {
        continue;
      }
      final part = info.fetchId.isEmpty
          ? message
          : message.getPart(info.fetchId);
      if (part == null || usedParts.contains(part)) {
        continue;
      }
      final data = toImageData(part, info.mediaType, configuration);
      final image = Element.tag('img')
        ..attributes['src'] = data
        ..attributes['alt'] = '${info.fileName}';
      final anchor = Element.tag('a')
        ..attributes['href'] = 'fetch://${info.fetchId}'
        ..append(image);
      if (position == null) {
        document.body?.append(anchor);
      } else {
        position.replaceWith(anchor);
      }
    }
  }

  static void _blockExternalImageAttributes(Document document) {
    for (final element in document.querySelectorAll(
      'img[srcset], source[srcset], video[poster], '
      '[background], input[type=image]',
    )) {
      // Drop the whole candidate list, leaving any embedded img[src] fallback.
      element.attributes.remove('srcset');
      for (final name in [
        'poster',
        'background',
        if (element.localName == 'input') 'src',
      ]) {
        final value = element.attributes[name];
        if (value != null && !_embeddedImage.hasMatch(value)) {
          element.attributes.remove(name);
        }
      }
    }
  }

  /// Converts the media in the given mime [part] into a base-64 representation
  static String toImageData(
    MimePart part,
    MediaType? mediaType,
    TransformConfiguration configuration,
  ) {
    var binary = part.decodeContentBinary()!;
    var mediaTypeText = mediaType?.text ?? 'image/png';
    if (configuration.maxImageWidth != null && binary.length > 64 * 1024) {
      final image = img.decodeImage(binary)!;
      if (image.width > configuration.maxImageWidth!) {
        final resized = img.copyResize(
          image,
          width: configuration.maxImageWidth,
        );
        final reducedBinary = img.encodePng(resized);
        // print(
        //     'reduced from ${binary.length} to ${reducedBinary.length}  / ${reducedBinary.length / binary.length}');
        binary = reducedBinary;
        mediaTypeText = 'image/png';
      }
    }
    final base64Data = base64Encode(binary);
    return 'data:$mediaTypeText;base64,$base64Data';
  }
}
