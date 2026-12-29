import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_toolbar_scaffold.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../../domain/contacts_logic.dart';
import '../../domain/contacts_models.dart';
import '../bloc/contacts_cubit.dart';
import '../contact_actions.dart';
import '../widgets/contact_form.dart';
import '../widgets/contact_sheet.dart';
import '../widgets/contact_tile.dart';

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key, this.actions = const DeviceContactActions()});

  final ContactActions actions;

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  final _search = TextEditingController();
  String _query = '';
  bool _clients = false;

  ContactsCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _cubit.loadColleagues();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _select(int index) {
    setState(() => _clients = index == 1);
    if (_clients) _cubit.openClients();
  }

  Future<void> _reload() => _clients
      ? _cubit.loadClients(waitForPeople: false)
      : _cubit.loadColleagues();

  Future<void> _launch(Uri uri, String problem) async {
    final opened = await widget.actions.open(uri);
    if (!opened && mounted) context.showAppMessage(problem);
  }

  void _open(ContactCard card) => showAppSheet<void>(
    context: context,
    builder: (_) => ContactSheet(card: card, actions: widget.actions),
  );

  Future<void> _add() async {
    final cubit = _cubit;
    final saved = await showAppSheet<bool>(
      context: context,
      builder: (_) =>
          BlocProvider.value(value: cubit, child: const ContactForm()),
    );
    if (saved == true && mounted) context.showAppMessage('Контакт добавлен');
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ContactsCubit, ContactsState>(
        builder: (context, state) {
          final section = _clients ? state.clients : state.colleagues;
          final updating =
              section.cards.isNotEmpty &&
              (section.loading || (_clients && state.loadingPeople));
          return AppTabScaffold(
            selectedIndex: _clients ? 1 : 0,
            onSelected: _select,
            toolbar: _toolbar(state),
            items: [
              const FloatingNavItem(
                label: 'Коллеги',
                icon: Icons.people_outline_rounded,
                selectedIcon: Icons.people_rounded,
              ),
              if (state.access.canSeeClients)
                const FloatingNavItem(
                  label: 'Клиенты',
                  icon: Icons.business_center_outlined,
                  selectedIcon: Icons.business_center_rounded,
                ),
            ],
            body: ResponsivePageBody(
              edgeToEdge: true,
              child: Builder(
                builder: (context) => Column(
                  children: [
                    if (state.access.canSeeClients)
                      PageGutter(child: _toolbar(state)),
                    SizedBox(
                      height: 10,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: updating
                            ? const LinearProgressIndicator(minHeight: 2)
                            : null,
                      ),
                    ),
                    Expanded(
                      child: RefreshIndicator.adaptive(
                        onRefresh: _reload,
                        child: _list(context, state, section),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );

  AppToolbarRow _toolbar(ContactsState state) => AppToolbarRow(
    search: AppSearchField(
      controller: _search,
      hint: _clients ? 'Имя, компания, телефон' : 'Имя, должность, почта',
      onChanged: (query) => setState(() => _query = query),
    ),
    actions: [
      if (_clients && state.access.canManageClients)
        AppToolButton(
          icon: Icons.add_rounded,
          tooltip: 'Добавить контакт',
          filled: true,
          onPressed: _add,
        ),
    ],
  );

  Widget _list(
    BuildContext context,
    ContactsState state,
    ContactsSection section,
  ) {
    final cards = searchContactCards(section.cards, _query);
    final error = section.error;
    final gutter = PageInsets.gutterOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth - gutter * 2 >= 620 ? 2 : 1;
        return CustomScrollView(
          key: ValueKey(_clients),
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(gutter, 2, gutter, 0),
              sliver: SliverList.list(
                children: [
                  if (error != null) AppErrorBanner(error, onRetry: _reload),
                  if (_clients && state.peopleIncomplete)
                    AppErrorBanner(
                      'Часть контактов не загрузилась',
                      onRetry: _reload,
                    ),
                ],
              ),
            ),
            if (cards.isEmpty)
              SliverToBoxAdapter(child: _placeholder(state, section))
            else
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                sliver: SliverList.separated(
                  itemCount: (cards.length / columns).ceil(),
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, row) => columns == 1
                      ? _tile(state, cards[row])
                      : _pair(state, cards, row * 2),
                ),
              ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 24 + MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _pair(ContactsState state, List<ContactCard> cards, int first) => Row(
    children: [
      Expanded(child: _tile(state, cards[first])),
      const SizedBox(width: 8),
      Expanded(
        child: first + 1 < cards.length
            ? _tile(state, cards[first + 1])
            : const SizedBox.shrink(),
      ),
    ],
  );

  Widget _tile(ContactsState state, ContactCard card) {
    final phone = phoneUri(card.phone);
    final mail = mailUri(card.email);
    final userId = state.access.userId;
    return ContactTile(
      key: ValueKey(card.id),
      card: card,
      isYou: userId != null && card.id == 'colleague-$userId',
      onTap: () => _open(card),
      onMail: mail == null
          ? null
          : () => _launch(mail, 'Не нашли почтовое приложение'),
      onCall: phone == null
          ? null
          : () => _launch(phone, 'Не удалось открыть набор номера'),
    );
  }

  Widget _placeholder(ContactsState state, ContactsSection section) {
    if (section.loading || (_clients && state.loadingPeople)) {
      return const Padding(
        padding: EdgeInsets.only(top: 72),
        child: Center(child: AppSpinner()),
      );
    }
    if (_query.trim().isNotEmpty) {
      return const AppEmptyState(
        icon: Icons.search_off_rounded,
        title: 'Никого не нашли',
        text: 'Попробуйте изменить запрос.',
      );
    }
    if (section.error != null) return const SizedBox.shrink();
    return AppEmptyState(
      icon: _clients
          ? Icons.business_center_outlined
          : Icons.people_outline_rounded,
      title: _clients ? 'Контактов клиентов пока нет' : 'Сотрудников пока нет',
      action: _clients && state.access.canManageClients
          ? FilledButton(
              onPressed: _add,
              style: appButtonStyle,
              child: const Text('Добавить первый'),
            )
          : null,
    );
  }
}
