import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/local_storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_layout.dart';
import '../../data/services/mock_market_feed.dart';
import '../../domain/models/watchlist_model.dart';
import '../order_ticket/order_ticket_sheet.dart';
import '../shared_widgets/empty_state_view.dart';
import '../shared_widgets/stock_list_tile.dart';
import 'add_stock_sheet.dart';

/// Feature 1: Multi-watchlist manager with horizontal tabs, create/rename/delete,
/// drag reordering, stock removal, and empty state handling.
class WatchlistScreen extends ConsumerStatefulWidget {
  const WatchlistScreen({super.key});

  @override
  ConsumerState<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends ConsumerState<WatchlistScreen> {
  String? _activeWatchlistId;

  WatchlistModel? _resolveActive(List<WatchlistModel> watchlists) {
    if (watchlists.isEmpty) return null;
    if (_activeWatchlistId != null) {
      final match =
          watchlists.where((w) => w.id == _activeWatchlistId).firstOrNull;
      if (match != null) return match;
    }
    return watchlists.first;
  }

  Future<void> _showNameDialog({WatchlistModel? existing}) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _WatchlistNameDialog(initialName: existing?.name),
    );

    if (result == null) return;
    if (existing == null) {
      final created =
          await ref.read(watchlistsProvider.notifier).createWatchlist(result);
      if (created != null && mounted) {
        setState(() => _activeWatchlistId = created.id);
      }
    } else {
      await ref
          .read(watchlistsProvider.notifier)
          .renameWatchlist(existing.id, result);
    }
  }

  Future<void> _confirmDelete(WatchlistModel watchlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Delete Watchlist?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Remove "${watchlist.name}" and its ${watchlist.symbols.length} tracked symbols?',
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.lossRed,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref
          .read(watchlistsProvider.notifier)
          .deleteWatchlist(watchlist.id);
      if (mounted) {
        setState(() => _activeWatchlistId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final watchlists = ref.watch(watchlistsProvider);
    final feed = ref.watch(marketFeedProvider);
    final active = _resolveActive(watchlists);

    if (active == null) {
      return ResponsiveLayout(
        child: EmptyStateView(
          icon: Icons.bookmark_add_outlined,
          title: 'No Watchlists Yet',
          subtitle:
              'Create a watchlist to organize and monitor your favorite NSE equities.',
          actionLabel: 'Create Watchlist',
          onAction: () => _showNameDialog(),
        ),
      );
    }

    return ResponsiveLayout(
      child: Column(
        children: [
          // Horizontal scrollable watchlist tabs + Create (+) + Overflow menu
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: watchlists.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final wl = watchlists[index];
                        final selected = wl.id == active.id;
                        return ChoiceChip(
                          key: ValueKey('tab_${wl.id}'),
                          label: Text('${wl.name} (${wl.symbols.length})'),
                          selected: selected,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() => _activeWatchlistId = wl.id);
                          },
                          selectedColor:
                              AppTheme.primaryAccent.withValues(alpha: 0.18),
                          backgroundColor: AppTheme.cardBackground,
                          side: BorderSide(
                            color: selected
                                ? AppTheme.primaryAccent
                                : AppTheme.borderSubtle,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? AppTheme.primaryAccent
                                : AppTheme.textSecondary,
                          ),
                          visualDensity: VisualDensity.compact,
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Create Watchlist',
                  onPressed: () => _showNameDialog(),
                  icon: const Icon(
                    Icons.add_circle_outline_rounded,
                    color: AppTheme.primaryAccent,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Watchlist Options',
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AppTheme.textSecondary,
                  ),
                  onSelected: (action) {
                    if (action == 'rename') {
                      _showNameDialog(existing: active);
                    } else if (action == 'delete') {
                      _confirmDelete(active);
                    } else if (action == 'add_stocks') {
                      AddStockSheet.show(context, watchlistId: active.id);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'add_stocks',
                      child: Row(
                        children: [
                          Icon(Icons.playlist_add_rounded, size: 18),
                          SizedBox(width: 10),
                          Text('Add / Remove Stocks'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'rename',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: 10),
                          Text('Rename Watchlist'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppTheme.lossRed,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete Watchlist',
                            style: TextStyle(color: AppTheme.lossRed),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (active.symbols.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Row(
                children: [
                  const Text(
                    'Hold drag handle to reorder',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () =>
                        AddStockSheet.show(context, watchlistId: active.id),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add Stocks'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.primaryAccent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),

          Expanded(
            child: active.symbols.isEmpty
                ? EmptyStateView(
                    icon: Icons.candlestick_chart_outlined,
                    title: '${active.name} is Empty',
                    subtitle:
                        'Add NSE equities to track live ticks, reorder priorities, and trade in one tap.',
                    actionLabel: 'Add Stocks',
                    onAction: () =>
                        AddStockSheet.show(context, watchlistId: active.id),
                  )
                : ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    buildDefaultDragHandles: false,
                    itemCount: active.symbols.length,
                    proxyDecorator: (child, index, animation) {
                      return Material(
                        color: Colors.transparent,
                        elevation: 6,
                        shadowColor: Colors.black54,
                        borderRadius: BorderRadius.circular(14),
                        child: child,
                      );
                    },
                    onReorderItem: (oldIndex, newIndex) {
                      ref
                          .read(watchlistsProvider.notifier)
                          .reorderSymbols(active.id, oldIndex, newIndex);
                    },
                    itemBuilder: (context, index) {
                      final symbol = active.symbols[index];
                      return Padding(
                        key: ValueKey(symbol),
                        padding: const EdgeInsets.only(bottom: 8),
                        child: StockListTile(
                          symbol: symbol,
                          tickListenable: feed.notifierFor(symbol),
                          onTap: () => OrderTicketSheet.show(
                            context,
                            symbol: symbol,
                          ),
                          leading: ReorderableDragStartListener(
                            index: index,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 8,
                              ),
                              child: Icon(
                                Icons.drag_indicator_rounded,
                                size: 20,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                          trailingAction: IconButton(
                            tooltip: 'Remove from watchlist',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppTheme.textMuted,
                            ),
                            onPressed: () {
                              ref
                                  .read(watchlistsProvider.notifier)
                                  .removeSymbol(active.id, symbol);
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _WatchlistNameDialog extends StatefulWidget {
  const _WatchlistNameDialog({this.initialName});

  final String? initialName;

  @override
  State<_WatchlistNameDialog> createState() => _WatchlistNameDialogState();
}

class _WatchlistNameDialogState extends State<_WatchlistNameDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  bool get _isEditing => widget.initialName != null;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = 'Watchlist name cannot be empty');
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _isEditing ? 'Rename Watchlist' : 'New Watchlist',
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        maxLength: 30,
        decoration: InputDecoration(
          hintText: 'e.g. Banking Leaders',
          errorText: _errorText,
          counterText: '',
        ),
        onChanged: (_) {
          if (_errorText != null) {
            setState(() => _errorText = null);
          }
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primaryAccent,
            foregroundColor: Colors.white,
          ),
          child: Text(_isEditing ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}
