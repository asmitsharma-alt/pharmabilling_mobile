class MedicineScanProfile {
  const MedicineScanProfile({this.barcode, this.packageText});

  final String? barcode;
  final String? packageText;
}

String? medicineBarcodeKey(String value) {
  final raw = value.trim();
  if (raw.isEmpty || raw.length > 512) return null;

  final gs1 =
      RegExp(r'^(?:\]d2|\]C1|\]Q3)?\(01\)(\d{14})(?:\(|$)').firstMatch(raw) ??
      RegExp(r'^(?:\]d2|\]C1|\]Q3)01(\d{14})').firstMatch(raw) ??
      RegExp(r'^01(\d{14}).*\x1d', dotAll: true).firstMatch(raw);
  final code = gs1?.group(1) ?? raw;
  if (RegExp(r'^\d+$').hasMatch(code) &&
      const {8, 12, 13, 14}.contains(code.length)) {
    var sum = 0;
    for (var i = 0; i < code.length - 1; i++) {
      sum += int.parse(code[i]) * ((code.length - i).isEven ? 3 : 1);
    }
    if ((10 - sum % 10) % 10 == int.parse(code[code.length - 1])) {
      return 'gtin:${code.padLeft(14, '0')}';
    }
  }
  if (RegExp(r'[\x00-\x1f\x7f]').hasMatch(raw)) return null;
  return 'raw:$raw';
}

// Keep decimals and doses intact, while treating 500mg and 500 mg alike.
String normalizePackageText(String text) => RegExp(r'\d+(?:[.,]\d+)?|[a-z]+')
    .allMatches(text.toLowerCase())
    .map((match) => match.group(0)!.replaceAll(',', '.'))
    .join(' ');

class MedicineScanCandidate {
  MedicineScanCandidate({
    required this.id,
    required this.name,
    required this.genericName,
    String? packageText,
  }) : labels =
           {
                 normalizePackageText(name),
                 if (packageText != null) normalizePackageText(packageText),
               }
               .where(
                 (label) =>
                     label.length >= 3 && RegExp('[a-z]').hasMatch(label),
               )
               .toList();

  final int id;
  final String name;
  final String genericName;
  final List<String> labels;
}

class MedicinePackageMatcher {
  MedicinePackageMatcher(Iterable<MedicineScanCandidate> catalog)
    : _catalog = catalog.toList() {
    for (var index = 0; index < _catalog.length; index++) {
      for (final label in _catalog[index].labels) {
        final separator = label.indexOf(' ');
        final firstWord = separator < 0 ? label : label.substring(0, separator);
        (_byFirstWord[firstWord] ??= []).add((index, ' $label '));
      }
    }
  }

  final List<MedicineScanCandidate> _catalog;
  final _byFirstWord = <String, List<(int, String)>>{};

  List<MedicineScanCandidate> match(Iterable<String> recognizedText) {
    final sections = recognizedText.take(120).map(normalizePackageText).toSet();
    final scores = <int, int>{};
    for (final section in sections) {
      final padded = ' $section ';
      for (final word in section.split(' ').toSet()) {
        final entries = _byFirstWord[word];
        if (entries == null) continue;
        for (final (index, label) in entries) {
          if (label.length > (scores[index] ?? 0) && padded.contains(label)) {
            scores[index] = label.length;
          }
        }
      }
    }
    final matches = scores.keys.toList()
      ..sort((a, b) {
        final byLength = scores[b]!.compareTo(scores[a]!);
        return byLength == 0 ? a.compareTo(b) : byLength;
      });
    return [for (final index in matches.take(12)) _catalog[index]];
  }
}
