/// Returns null when [url] is an absolute `https://` URL with a host,
/// otherwise a French error message.
String? validateMediaUrl(String url) {
  if (url.isEmpty) return 'Le lien est obligatoire.';
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.isAbsolute || uri.host.isEmpty) {
    return 'Ce lien n\'est pas une URL valide.';
  }
  if (uri.scheme != 'https') {
    return 'Le lien doit commencer par https://.';
  }
  return null;
}
