import '../../models/audio_teaching.dart';

final _leadingNumberPattern = RegExp(r'^\s*(\d+)\s*[.\-)]');

const _accents = 'àâäáãéèêëíìîïóòôöõúùûüçñ';
const _plain = 'aaaaaeeeeiiiiooooouuuucn';

/// Lowercase, accent-free form so "Écoute" sorts with "ecoute", not after "z".
String _alphaKey(String title) {
  final lower = title.trim().toLowerCase();
  final buffer = StringBuffer();
  for (final ch in lower.split('')) {
    final i = _accents.indexOf(ch);
    buffer.write(i >= 0 ? _plain[i] : ch);
  }
  return buffer.toString();
}

/// Sorts a category's audios: unnumbered titles first, alphabetically, then
/// numbered ones ("1. …", "2. …") by number, whatever the upload order.
List<AudioTeaching> sortAudiosByPublicationOrder(List<AudioTeaching> audios) {
  int? numberOf(AudioTeaching a) {
    final match = _leadingNumberPattern.firstMatch(a.title);
    return match != null ? int.tryParse(match.group(1)!) : null;
  }

  final sorted = [...audios]..sort((a, b) {
      final na = numberOf(a);
      final nb = numberOf(b);
      if (na != null && nb != null) return na.compareTo(nb);
      if (na != null) return 1;
      if (nb != null) return -1;
      final byTitle = _alphaKey(a.title).compareTo(_alphaKey(b.title));
      return byTitle != 0 ? byTitle : a.createdAt.compareTo(b.createdAt);
    });
  return sorted;
}
