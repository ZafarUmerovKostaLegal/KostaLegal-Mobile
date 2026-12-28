import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/account_access.dart';
import '../../../../core/i18n/app_strings.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../festive/presentation/festive_controller.dart';
import '../../../festive/presentation/widgets/garland.dart';
import '../../../festive/presentation/widgets/santa_flight.dart';
import '../../../festive/presentation/widgets/snow_bank.dart';
import '../../../festive/presentation/widgets/xmas_tree.dart';
import '../../../secret_santa/domain/santa_models.dart';
import '../../../secret_santa/presentation/santa_button.dart';
import '../../../secret_santa/presentation/santa_sheet.dart';
import '../../domain/hub_tile_order_repository.dart';
import '../../model/hub_create_action.dart';
import '../../model/hub_search.dart';
import '../../model/hub_sections.dart';
import '../../model/hub_tile.dart';
import '../hub_badge_routes.dart';
import '../hub_badges_cubit.dart';
import '../widgets/home_hub_greeting.dart';
import '../widgets/home_hub_sheets.dart';
import '../widgets/home_nav_tiles.dart';
import '../widgets/home_search_bar.dart';
import '../widgets/home_search_empty.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.tileOrder, this.santa});

  final HubTileOrderRepository tileOrder;
  final SantaRepository? santa;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();
  String _query = '';
  HubSectionId? _section;

  bool get _filtering => _query.isNotEmpty || _section != null;

  HubBadgesCubit? _badges;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _badges = context.read<HubBadgesCubit?>();
    _bindBadges(context.read<AuthBloc>().state);
  }

  void _bindBadges(AuthState state) {
    if (state is AuthLoading) return;
    final user = state is AuthAuthenticated ? state.user : null;
    _badges?.bind(
      user == null || isMeetingRoomAccount(user.email) ? null : user,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _badges?.resume();
    if (state == AppLifecycleState.paused) _badges?.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _badges?.pause();
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _onQuery(String text) {
    final query = normalizeHubSearch(text);
    if (query == _query) return;
    setState(() => _query = query);
    _scrollToTop();
  }

  void _clearQuery() {
    _search.clear();
    _onQuery('');
  }

  void _reset() {
    _searchFocus.unfocus();
    _search.clear();
    setState(() {
      _query = '';
      _section = null;
    });
    _scrollToTop();
  }

  Future<void> _open(HubNavTile tile) async {
    _searchFocus.unfocus();
    await context.push(hubTilePath(context, tile));
    unawaited(_badges?.refresh());
    if (mounted) _clearQuery();
  }

  void _onSubmitted(List<HubNavTile> tiles) {
    if (_query.isEmpty) return;
    final matches = filterHubTiles(tiles, query: _query, section: _section);
    if (matches.length == 1) _open(matches.single);
  }

  Future<void> _openFilter(List<HubNavTile> tiles) async {
    _searchFocus.unfocus();
    final choice = await showHubFilterSheet(
      context: context,
      tiles: tiles,
      selected: _section,
    );
    if (choice == null || !mounted) return;
    setState(() => _section = choice.section);
    _scrollToTop();
  }

  Future<void> _openCreate(List<HubCreateAction> actions) async {
    _searchFocus.unfocus();
    final action = await showHubCreateSheet(context: context, actions: actions);
    if (action != null && mounted) context.push(action.location);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (_, state) => _bindBadges(state),
      builder: (context, state) {
        final loading = state is AuthLoading;
        final user = state is AuthAuthenticated ? state.user : null;
        return PopScope(
          canPop: !_filtering,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _reset();
          },
          child: _content(context, user, loading),
        );
      },
    );
  }

  Widget _greeting(
    BuildContext context,
    User? user,
    bool loading,
    bool festive,
  ) {
    final santa = widget.santa;
    final greeting = HomeHubGreeting(user: user, loading: loading);
    if (santa == null || user == null) return greeting;
    final label = AppStrings.of(context).secretSanta;
    void open() {
      _searchFocus.unfocus();
      unawaited(showSecretSanta(context, santa));
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: greeting),
        const SizedBox(width: 8),
        festive
            ? XmasTree(label: label, onOpen: open)
            : SantaButton(label: label, onPressed: open),
      ],
    );
  }

  Widget _content(BuildContext context, User? user, bool loading) {
    final tiles = buildHubTiles(user, loading: loading);
    final searchable = user != null && !isMeetingRoomAccount(user.email);
    final visible = searchable
        ? filterHubTiles(tiles, query: _query, section: _section)
        : tiles;
    final createActions = availableCreateActions(user);
    final festive = context.select<FestiveController?, bool>(
      (c) => c?.visible ?? false,
    );
    final barSpace = searchable
        ? kHomeSearchBarHeight + kHomeSearchBarMargin
        : 0.0;

    return Stack(
      children: [
        Positioned.fill(
          child: ListView(
            controller: _scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              16,
              16 + MediaQuery.paddingOf(context).top,
              16,
              28 + barSpace + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              if (festive) const _HomeSky(),
              _greeting(context, user, loading, festive),
              const SizedBox(height: 18),
              if (searchable && _filtering && visible.isEmpty)
                HomeSearchEmpty(onReset: _reset)
              else
                HomeNavTiles(
                  tiles: visible,
                  festive: festive,
                  tileOrder: widget.tileOrder,
                  reorderable: _query.isEmpty,
                  onOpen: _open,
                ),
            ],
          ),
        ),
        if (festive)
          const Positioned(left: 0, right: 0, bottom: 0, child: SnowBank()),
        if (searchable)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: HomeSearchBar(
              controller: _search,
              focusNode: _searchFocus,
              filterActive: _section != null,
              onChanged: _onQuery,
              onSubmitted: (_) => _onSubmitted(tiles),
              onClear: _clearQuery,
              onFilter: () => _openFilter(tiles),
              onCreate: createActions.isEmpty
                  ? null
                  : () => _openCreate(createActions),
            ),
          ),
      ],
    );
  }
}

class _HomeSky extends StatelessWidget {
  const _HomeSky();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 66,
    child: LayoutBuilder(
      builder: (context, box) => OverflowBox(
        alignment: Alignment.topCenter,
        minWidth: box.maxWidth + 32,
        maxWidth: box.maxWidth + 32,
        minHeight: 0,
        maxHeight: 110,
        child: Transform.translate(
          offset: const Offset(0, -16),
          child: const Stack(children: [Garland(), SantaFlight()]),
        ),
      ),
    ),
  );
}
