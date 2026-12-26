## 3.0.2
- Security: Add a Content Security Policy to full HTML output that blocks scripts, frames, objects, and form submissions. Also strip `srcdoc` attributes and `data:` navigation links while preserving embedded `data:` images.
- Privacy: When `blockExternalImages` is enabled, remove external image sources, `srcset` candidates, and external video posters. The policy also blocks external CSS image loads in full HTML output while allowing embedded images.
- Security: Remove SVG `<animate>` and `<set>` elements from full and body-only HTML output to prevent them from changing link targets after filtering.

Thanks to [@kta1kri](https://github.com/kta1kri) for reporting the script execution and external image issues, and to [Saiyam Verma (@Vermasaiyam)](https://github.com/Vermasaiyam) for reporting the SVG issue.

## 3.0.1
- Security: Strip inline event handlers, `javascript:` URLs in common URL attributes, and active elements such as iframes and forms from rendered email by default.
- Bugfix: Fix truncated or malformed links when converting plain-text emails to HTML ([#9](https://github.com/Enough-Software/enough_mail_html/pull/9)).
- Bugfix: Preserve CSS properties such as `max-width` and `border-width` when removing inline `width` declarations ([#10](https://github.com/Enough-Software/enough_mail_html/pull/10)).

Thanks to [Saiyam Verma (@Vermasaiyam)](https://github.com/Vermasaiyam) for the fixes and security report.

## 3.0.0
- Update the `enough_mail` dependency to `^3.0.2`.
- Render text and unreferenced inline images in MIME order in `multipart/mixed` messages. Images referenced by HTML stay where they’re referenced without being duplicated.

## 2.0.2
- Update dependencies

## 2.0.1
- Update dependencies
- Improve documentation

## 2.0.0
- New `preferPlainText` option to use the mime message's plain text instead of the html part when available.
- Convert HTML line-breaks to plain text line-breaks when calling `HtmlToPlainTextConverter.convert(String html);` 
- New `enableDarkMode` option to improve dark mode display for older browser engines
- Ensure compatibility with enough_mail 2.0.0
- Improve documentation


## 1.3.0
- Do not include the `enough_mail` package automatically to keep documentation simpler

## 1.2.0
- Add `HtmlToPlainTextConverter` with HTML to plain text conversion

## 1.1.0
- Fix link detection and replace in plain text messages
- Use fetchId rather than the content-ID for inline images. Links starting with `fetch://` will be generated.

## 1.0.0
- `enough_mail_html` is now [null safe](https://dart.dev/null-safety/tour) #6
- use URL safe links when linking an embedded image with a `content-ID`
- limit image width in `<img>` elements when `maxImageWidth` is specified


## 0.4.0
- override `<meta charset="...">` elements to always be UTF-8
- add `quoteToHtml(...)` extension method to `MimeMessage`
- recognize and handle any links in plain text messages

## 0.3.0
- allow to specify the `maxImageWidth` when generating the HTML, this preserves memory
- surround inline images with cid:// links - #5
- remove common invalid characters at end of links

## 0.2.1
- Always setting the `Content-Type` meta attribute to use 'utf-8' encoding
- Add inline images even when they are not referenced

## 0.2.0

- Added plain text transformations:
  - Convert line breaks into `<br/>` tags
  - Convert https lins into `<a>` tags

## 0.1.1

- Fixes transformation of plain text messages

## 0.1.0

- Initial version
