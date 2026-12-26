import 'strings.dart';

/// The leagues the sync job fetches, grouped for the picker. The same ids as
/// in the Android repository's scripts/sync_engine.py.
class League {
  const League(this.id, this.name, this.region, [this.country]);
  final String id, name, region;

  /// The device country that opens on this league.
  final String? country;
}

const leagues = [
  League('superlig', 'Süper Lig', 'region_tr', 'TR'),
  League('ucl', 'Champions League', 'region_cups'),
  League('uel', 'Europa League', 'region_cups'),
  League('epl', 'Premier League', 'region_europe', 'GB'),
  League('championship', 'Championship', 'region_europe'),
  League('laliga', 'La Liga', 'region_europe', 'ES'),
  League('bundesliga', 'Bundesliga', 'region_europe', 'DE'),
  League('seriea', 'Serie A', 'region_europe', 'IT'),
  League('ligue1', 'Ligue 1', 'region_europe', 'FR'),
  League('eredivisie', 'Eredivisie', 'region_europe', 'NL'),
  League('primeira', 'Primeira Liga', 'region_europe', 'PT'),
  League('proleague', 'Pro League', 'region_europe', 'BE'),
  League('scotprem', 'Scottish Premiership', 'region_europe'),
  League('greek', 'Super League Greece', 'region_europe', 'GR'),
  League('mls', 'MLS', 'region_americas', 'US'),
  League('ligamx', 'Liga MX', 'region_americas', 'MX'),
  League('brasileirao', 'Brasileirão', 'region_americas', 'BR'),
  League('argentina', 'Liga Argentina', 'region_americas', 'AR'),
  League('saudi', 'Saudi Pro League', 'region_asia', 'SA'),
];

String leagueName(String id) =>
    leagues.where((l) => l.id == id).map((l) => l.name).firstOrNull ?? id;

/// Regions in picker order, the one holding [country]'s league first.
List<String> regions(String? country) {
  const all = ['region_tr', 'region_cups', 'region_europe', 'region_americas', 'region_asia'];
  final home = leagues.where((l) => l.country == country).map((l) => l.region).firstOrNull;
  return [?home, ...all.where((r) => r != home)];
}

String regionName(String key) => t(key);
