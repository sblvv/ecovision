/// Модели нормализованного ответа сервера EcoVision.
/// Формат одинаков для облачного и локального режима.

class ReferenceImage {
  ReferenceImage({required this.url, this.thumbnailUrl, this.organ, this.author, this.license});

  final String url;
  final String? thumbnailUrl;
  final String? organ;
  final String? author;
  final String? license;

  factory ReferenceImage.fromJson(Map<String, dynamic> j) => ReferenceImage(
        url: j['url'] as String,
        thumbnailUrl: j['thumbnail_url'] as String?,
        organ: j['organ'] as String?,
        author: j['author'] as String?,
        license: j['license'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'url': url,
        'thumbnail_url': thumbnailUrl,
        'organ': organ,
        'author': author,
        'license': license,
      };
}

class PlantMatch {
  PlantMatch({
    required this.scientificName,
    this.scientificNameFull,
    this.commonNames = const [],
    this.russianName,
    required this.displayName,
    this.genus,
    this.family,
    required this.score,
    this.gbifId,
    this.powoId,
    this.iucnCategory,
    this.images = const [],
  });

  final String scientificName;
  final String? scientificNameFull;
  final List<String> commonNames;
  final String? russianName;
  final String displayName;
  final String? genus;
  final String? family;
  final double score;
  final String? gbifId;
  final String? powoId;
  final String? iucnCategory;
  final List<ReferenceImage> images;

  factory PlantMatch.fromJson(Map<String, dynamic> j) => PlantMatch(
        scientificName: j['scientific_name'] as String,
        scientificNameFull: j['scientific_name_full'] as String?,
        commonNames: ((j['common_names'] as List?) ?? const []).cast<String>(),
        russianName: j['russian_name'] as String?,
        displayName: (j['display_name'] as String?) ?? j['scientific_name'] as String,
        genus: j['genus'] as String?,
        family: j['family'] as String?,
        score: ((j['score'] as num?) ?? 0).toDouble(),
        gbifId: j['gbif_id'] as String?,
        powoId: j['powo_id'] as String?,
        iucnCategory: j['iucn_category'] as String?,
        images: ((j['images'] as List?) ?? const [])
            .map((e) => ReferenceImage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'scientific_name': scientificName,
        'scientific_name_full': scientificNameFull,
        'common_names': commonNames,
        'russian_name': russianName,
        'display_name': displayName,
        'genus': genus,
        'family': family,
        'score': score,
        'gbif_id': gbifId,
        'powo_id': powoId,
        'iucn_category': iucnCategory,
        'images': images.map((e) => e.toJson()).toList(),
      };
}

class PlantDetail {
  PlantDetail({required this.key, required this.title, required this.value, required this.source});

  final String key;
  final String title;
  final String value;
  final String source;

  factory PlantDetail.fromJson(Map<String, dynamic> j) => PlantDetail(
        key: j['key'] as String,
        title: j['title'] as String,
        value: j['value'] as String,
        source: j['source'] as String,
      );

  Map<String, dynamic> toJson() => {'key': key, 'title': title, 'value': value, 'source': source};
}

class PlantDescription {
  PlantDescription({required this.text, required this.source, this.url});

  final String text;
  final String source;
  final String? url;

  factory PlantDescription.fromJson(Map<String, dynamic> j) =>
      PlantDescription(text: j['text'] as String, source: j['source'] as String, url: j['url'] as String?);

  Map<String, dynamic> toJson() => {'text': text, 'source': source, 'url': url};
}

class SourceLink {
  SourceLink({required this.title, required this.url});

  final String title;
  final String url;

  factory SourceLink.fromJson(Map<String, dynamic> j) =>
      SourceLink(title: j['title'] as String, url: j['url'] as String);

  Map<String, dynamic> toJson() => {'title': title, 'url': url};
}

class IdentifyResult {
  IdentifyResult({
    required this.bestMatch,
    this.alternatives = const [],
    this.description,
    this.details = const [],
    this.warnings = const [],
    this.links = const [],
    required this.project,
    this.disclaimer = '',
  });

  final PlantMatch bestMatch;
  final List<PlantMatch> alternatives;
  final PlantDescription? description;
  final List<PlantDetail> details;
  final List<String> warnings;
  final List<SourceLink> links;
  final String project;
  final String disclaimer;

  factory IdentifyResult.fromJson(Map<String, dynamic> j) => IdentifyResult(
        bestMatch: PlantMatch.fromJson(j['best_match'] as Map<String, dynamic>),
        alternatives: ((j['alternatives'] as List?) ?? const [])
            .map((e) => PlantMatch.fromJson(e as Map<String, dynamic>))
            .toList(),
        description: j['description'] == null
            ? null
            : PlantDescription.fromJson(j['description'] as Map<String, dynamic>),
        details: ((j['details'] as List?) ?? const [])
            .map((e) => PlantDetail.fromJson(e as Map<String, dynamic>))
            .toList(),
        warnings: ((j['warnings'] as List?) ?? const []).cast<String>(),
        links: ((j['links'] as List?) ?? const [])
            .map((e) => SourceLink.fromJson(e as Map<String, dynamic>))
            .toList(),
        project: (j['project'] as String?) ?? 'all',
        disclaimer: (j['disclaimer'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'best_match': bestMatch.toJson(),
        'alternatives': alternatives.map((e) => e.toJson()).toList(),
        'description': description?.toJson(),
        'details': details.map((e) => e.toJson()).toList(),
        'warnings': warnings,
        'links': links.map((e) => e.toJson()).toList(),
        'project': project,
        'disclaimer': disclaimer,
      };
}
