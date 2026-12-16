import 'package:flutter/material.dart';

import '../../theme/app_typography.dart';
import '../home/home_preview_cards.dart';

/// Full-screen scoped search page matching Home's [SearchPage] app bar and
/// autofocused search input for Bookings, Purchases, and Messages.
class ScopedSearchPage<T> extends StatefulWidget {
  const ScopedSearchPage({
    super.key,
    required this.hintText,
    required this.loadItems,
    required this.matches,
    required this.itemBuilder,
    required this.emptyStateBuilder,
    required this.noMatchesBuilder,
    this.searchFieldKey,
    this.listenable,
    this.listPadding = const EdgeInsets.fromLTRB(20, 12, 20, 24),
    this.separatorBuilder,
  });

  final String hintText;
  final List<T> Function() loadItems;
  final bool Function(T item, String query) matches;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget Function(BuildContext context) emptyStateBuilder;
  final Widget Function(BuildContext context, String query) noMatchesBuilder;
  final Key? searchFieldKey;
  final Listenable? listenable;
  final EdgeInsetsGeometry listPadding;
  final IndexedWidgetBuilder? separatorBuilder;

  @override
  State<ScopedSearchPage<T>> createState() => _ScopedSearchPageState<T>();
}

class _ScopedSearchPageState<T> extends State<ScopedSearchPage<T>> {
  static const _navy = Color(0xFF1A1851);
  static const _ink = Color(0xFF17172A);
  static const _border = Color(0xFFE2E8F0);

  final _query = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.listenable?.addListener(_onListenableChanged);
  }

  @override
  void didUpdateWidget(covariant ScopedSearchPage<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable?.removeListener(_onListenableChanged);
      widget.listenable?.addListener(_onListenableChanged);
    }
  }

  @override
  void dispose() {
    widget.listenable?.removeListener(_onListenableChanged);
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onListenableChanged() {
    if (mounted) setState(() {});
  }

  void _clearSearch() {
    setState(() => _query.clear());
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rawQuery = _query.text.trim();
    final searching = rawQuery.isNotEmpty;
    const inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(24)),
      borderSide: BorderSide(color: _navy),
    );
    final allItems = widget.loadItems();
    final filtered = searching
        ? allItems
              .where((item) => widget.matches(item, rawQuery.toLowerCase()))
              .toList(growable: false)
        : allItems;

    final Widget body;
    if (allItems.isEmpty) {
      body = widget.emptyStateBuilder(context);
    } else if (filtered.isEmpty) {
      body = widget.noMatchesBuilder(context, rawQuery);
    } else if (widget.separatorBuilder != null) {
      body = ListView.separated(
        padding: widget.listPadding,
        itemCount: filtered.length,
        separatorBuilder: widget.separatorBuilder!,
        itemBuilder: (context, index) =>
            widget.itemBuilder(context, filtered[index]),
      );
    } else {
      body = ListView.builder(
        padding: widget.listPadding,
        itemCount: filtered.length,
        itemBuilder: (context, index) =>
            widget.itemBuilder(context, filtered[index]),
      );
    }

    return Theme(
      data: theme.copyWith(
        iconTheme: const IconThemeData(color: _navy),
        textTheme: AppTypography.textTheme(theme.textTheme).apply(
          bodyColor: _navy,
          displayColor: _navy,
        ),
        colorScheme: ColorScheme.fromSeed(
          seedColor: _navy,
          primary: _navy,
          secondary: HomeAppColors.gold,
          surface: Colors.white,
          brightness: Brightness.light,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: _navy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leadingWidth: 52,
          leading: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Center(
              child: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back, size: 22),
                style: IconButton.styleFrom(
                  foregroundColor: _navy,
                  fixedSize: const Size(42, 42),
                  minimumSize: const Size(42, 42),
                ),
              ),
            ),
          ),
          titleSpacing: 0,
          title: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: TextField(
              key: widget.searchFieldKey,
              controller: _query,
              focusNode: _focus,
              autofocus: true,
              textInputAction: TextInputAction.search,
              cursorColor: _navy,
              style: AppTypography.text(color: _navy, fontSize: 14),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                hoverColor: Colors.transparent,
                focusColor: Colors.transparent,
                isDense: true,
                hintText: widget.hintText,
                hintStyle: const TextStyle(fontSize: 12.5, color: _ink),
                suffixIconColor: _navy,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                border: inputBorder,
                enabledBorder: inputBorder.copyWith(
                  borderSide: const BorderSide(color: _border),
                ),
                focusedBorder: inputBorder.copyWith(
                  borderSide: const BorderSide(color: _navy, width: 1.5),
                ),
                suffixIcon: searching
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded),
                        style: IconButton.styleFrom(
                          hoverColor: Colors.transparent,
                          highlightColor: Colors.transparent,
                        ),
                        onPressed: _clearSearch,
                      )
                    : const Icon(Icons.search_rounded),
              ),
            ),
          ),
        ),
        body: SafeArea(top: false, child: body),
      ),
    );
  }
}
