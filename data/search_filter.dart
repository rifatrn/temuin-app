import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/enums.dart';
import 'models.dart';

class SearchFilter {
  const SearchFilter({
    this.query = '',
    this.type,
    this.category,
    this.withinDays,
    this.onlyActive = true,
    this.newestFirst = true,
  });

  final String query;
  final ReportType? type;
  final ItemCategory? category;
  final int? withinDays;
  final bool onlyActive;
  final bool newestFirst;

  /// Jumlah filter lanjutan yang aktif (untuk badge tombol Filter).
  int get advancedCount =>
      (withinDays != null ? 1 : 0) + (!onlyActive ? 1 : 0) + (!newestFirst ? 1 : 0);
}

class SearchFilterNotifier extends Notifier<SearchFilter> {
  @override
  SearchFilter build() => const SearchFilter();

  void setQuery(String q) => state = SearchFilter(
        query: q,
        type: state.type,
        category: state.category,
        withinDays: state.withinDays,
        onlyActive: state.onlyActive,
        newestFirst: state.newestFirst,
      );

  void setType(ReportType? t) => state = SearchFilter(
        query: state.query,
        type: t,
        category: state.category,
        withinDays: state.withinDays,
        onlyActive: state.onlyActive,
        newestFirst: state.newestFirst,
      );

  void setCategory(ItemCategory? c) => state = SearchFilter(
        query: state.query,
        type: state.type,
        category: c,
        withinDays: state.withinDays,
        onlyActive: state.onlyActive,
        newestFirst: state.newestFirst,
      );

  void setWithinDays(int? d) => state = SearchFilter(
        query: state.query,
        type: state.type,
        category: state.category,
        withinDays: d,
        onlyActive: state.onlyActive,
        newestFirst: state.newestFirst,
      );

  void setOnlyActive(bool v) => state = SearchFilter(
        query: state.query,
        type: state.type,
        category: state.category,
        withinDays: state.withinDays,
        onlyActive: v,
        newestFirst: state.newestFirst,
      );

  void setNewestFirst(bool v) => state = SearchFilter(
        query: state.query,
        type: state.type,
        category: state.category,
        withinDays: state.withinDays,
        onlyActive: state.onlyActive,
        newestFirst: v,
      );

  void reset() => state = const SearchFilter();
}

final searchFilterProvider =
    NotifierProvider<SearchFilterNotifier, SearchFilter>(SearchFilterNotifier.new);

List<Report> applyFilter(List<Report> all, SearchFilter f) {
  final words = f.query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();

  final result = all.where((r) {
    if (f.onlyActive && !r.isOpenForSearch) return false;
    if (f.type != null && r.type != f.type) return false;
    if (f.category != null && r.category != f.category) return false;
    if (f.withinDays != null &&
        DateTime.now().difference(r.createdAt).inDays > f.withinDays!) {
      return false;
    }
    if (words.isNotEmpty) {
      final haystack =
          '${r.title} ${r.description} ${r.location} ${r.category.label}'
              .toLowerCase();
      for (final w in words) {
        if (!haystack.contains(w)) return false;
      }
    }
    return true;
  }).toList();

  result.sort((a, b) => f.newestFirst
      ? b.createdAt.compareTo(a.createdAt)
      : a.createdAt.compareTo(b.createdAt));
  return result;
}
