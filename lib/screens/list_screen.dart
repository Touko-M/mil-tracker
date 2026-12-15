import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/aircraft_types.dart';
import '../formatting.dart';
import '../models/aircraft.dart';
import '../state/aircraft_controller.dart';
import '../widgets/category_icon.dart';
import '../widgets/category_style.dart';
import '../widgets/empty_filter_message.dart';
import '../widgets/error_retry_view.dart';
import '../widgets/refresh_feedback.dart';
import 'detail_screen.dart';

/// Searchable, filterable list of aircraft.
///
/// Stateful only because the search [TextField] needs a
/// [TextEditingController] (which must be created once and disposed). The
/// search text itself lives in [AircraftController] so the map sees it too.
class ListScreen extends StatefulWidget {
  const ListScreen({super.key});

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    // The screen is recreated each time it is opened, but the controller
    // outlives it: start with whatever search was typed last time.
    // `read` (not `watch`) because initState runs once and must not subscribe.
    _searchController = TextEditingController(
      text: context.read<AircraftController>().searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    context.read<AircraftController>().clearFilters();
  }

  @override
  Widget build(BuildContext context) {
    // `watch` subscribes: this build method re-runs on every notifyListeners.
    final controller = context.watch<AircraftController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Aircraft')),
      // A switch *expression* over the sealed LoadState: the compiler checks
      // that every state is handled.
      body: switch (controller.state) {
        Loading() => const Center(child: CircularProgressIndicator()),
        LoadFailed(:final message) => ErrorRetryView(
          message: message,
          onRetry: controller.load,
        ),
        Loaded() => Column(
          children: [
            _buildSearchField(controller),
            _buildFilterChips(controller),
            const Divider(height: 1),
            Expanded(child: _buildResults(controller)),
          ],
        ),
      },
    );
  }

  Widget _buildSearchField(AircraftController controller) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: TextField(
        controller: _searchController,
        onChanged: controller.setSearchQuery,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Callsign, registration or type',
          prefixIcon: const Icon(Icons.search),
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: controller.searchQuery.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    controller.setSearchQuery('');
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildFilterChips(AircraftController controller) {
    final selected = controller.selectedCategories;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        spacing: 8,
        children: [
          FilterChip(
            avatar: const Icon(Icons.star),
            label: const Text('Following'),
            selected: controller.followingOnly,
            onSelected: controller.setFollowingOnly,
          ),
          for (final category in AircraftCategory.values)
            FilterChip(
              avatar: CategoryIcon(category),
              label: Text(category.label),
              selected: selected.contains(category),
              onSelected: (_) => controller.toggleCategory(category),
            ),
        ],
      ),
    );
  }

  Widget _buildResults(AircraftController controller) {
    final aircraft = controller.filteredAircraft;

    if (aircraft.isEmpty) {
      return controller.hasActiveFilters
          ? _EmptyState(
              message: emptyFilterMessage(
                controller,
                fallback: 'No aircraft match your filters.',
              ),
              onClearFilters: _clearFilters,
            )
          : const _EmptyState(
              message: 'No military aircraft are broadcasting right now.',
            );
    }

    // Pull down to refresh. The Future returned by onRefresh keeps the
    // indicator spinning until the refresh is done.
    return RefreshIndicator(
      onRefresh: () => refreshWithFeedback(context, manual: true),
      // ListView.builder only builds the rows that are on screen, like
      // LazyColumn in Compose.
      child: ListView.builder(
        // Allow pulling even when the list is too short to scroll.
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: aircraft.length,
        itemBuilder: (context, index) => _AircraftTile(
          aircraft: aircraft[index],
          followed: controller.isFollowed(aircraft[index].hex),
        ),
      ),
    );
  }
}

class _AircraftTile extends StatelessWidget {
  const _AircraftTile({required this.aircraft, required this.followed});

  final Aircraft aircraft;
  final bool followed;

  @override
  Widget build(BuildContext context) {
    final category = aircraft.category;
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: category.color.withValues(alpha: 0.15),
        child: CategoryIcon(category),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(aircraft.displayName, overflow: TextOverflow.ellipsis),
          ),
          if (followed) ...[
            const SizedBox(width: 4),
            const Icon(Icons.star, size: 16, color: Colors.amber),
          ],
        ],
      ),
      subtitle: Text(aircraft.typeName, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(formatAltitude(aircraft), style: textTheme.bodyMedium),
          Text(formatSpeed(aircraft.groundSpeedKt), style: textTheme.bodySmall),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => DetailScreen(hex: aircraft.hex),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message, this.onClearFilters});

  final String message;

  /// Null hides the button (nothing to clear).
  final VoidCallback? onClearFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (onClearFilters != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onClearFilters,
                icon: const Icon(Icons.filter_alt_off),
                label: const Text('Clear filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
