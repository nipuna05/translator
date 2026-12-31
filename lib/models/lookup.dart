import 'entry.dart';

/// A translation the user has seen, kept for history and favourites.
class Lookup {
  const Lookup({
    required this.from,
    required this.to,
    required this.source,
    required this.target,
  });

  final String from;
  final String to;
  final String source;
  final String target;

  /// The same word between the same languages is one item.
  String get key => '$from|$to|${normalize(source)}';

  Map<String, dynamic> toJson() =>
      {'from': from, 'to': to, 'source': source, 'target': target};

  factory Lookup.fromJson(Map<String, dynamic> json) => Lookup(
        from: json['from'] as String,
        to: json['to'] as String,
        source: json['source'] as String,
        target: json['target'] as String,
      );
}
