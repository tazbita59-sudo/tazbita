import 'package:url_launcher/url_launcher.dart';

/// Opens a private document (a CV) from a signed, short-lived link.
///
/// The link carries its own permission, so the platform can render the file in
/// the browser even though the app bundles no PDF viewer. Web and mobile share
/// this one path on purpose.
Future<bool> openDocumentUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
