import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/contacts_logic.dart';
import '../../domain/contacts_models.dart';
import '../../domain/contacts_repository.dart';

const _parallelRequests = 6;
const _emitEvery = 24;

class ContactsAccess extends Equatable {
  const ContactsAccess({
    this.userId,
    this.canSeeClients = false,
    this.canManageClients = false,
  });

  final int? userId;
  final bool canSeeClients;
  final bool canManageClients;

  @override
  List<Object?> get props => [userId, canSeeClients, canManageClients];
}

class ContactsSection extends Equatable {
  const ContactsSection({
    this.cards = const [],
    this.loading = true,
    this.error,
  });

  final List<ContactCard> cards;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [cards, loading, error];
}

class ContactsState extends Equatable {
  const ContactsState({
    this.access = const ContactsAccess(),
    this.colleagues = const ContactsSection(),
    this.clients = const ContactsSection(),
    this.companies = const [],
    this.loadingPeople = false,
    this.peopleIncomplete = false,
  });

  final ContactsAccess access;
  final ContactsSection colleagues;
  final ContactsSection clients;
  final List<ContactClient> companies;
  final bool loadingPeople;
  final bool peopleIncomplete;

  ContactsState copyWith({
    ContactsSection? colleagues,
    ContactsSection? clients,
    List<ContactClient>? companies,
    bool? loadingPeople,
    bool? peopleIncomplete,
  }) => ContactsState(
    access: access,
    colleagues: colleagues ?? this.colleagues,
    clients: clients ?? this.clients,
    companies: companies ?? this.companies,
    loadingPeople: loadingPeople ?? this.loadingPeople,
    peopleIncomplete: peopleIncomplete ?? this.peopleIncomplete,
  );

  @override
  List<Object?> get props => [
    access,
    colleagues,
    clients,
    companies,
    loadingPeople,
    peopleIncomplete,
  ];
}

class ContactsCubit extends Cubit<ContactsState> {
  ContactsCubit({
    required ContactsRepository repository,
    required ContactsAccess access,
  }) : _repository = repository,
       super(ContactsState(access: access));

  final ContactsRepository _repository;
  final _people = <String, List<ClientPerson>>{};
  bool _clientsOpened = false;
  int _request = 0;

  void _emit(ContactsState next) {
    if (!isClosed) emit(next);
  }

  Future<void> loadColleagues() async {
    _emit(
      state.copyWith(
        colleagues: ContactsSection(cards: state.colleagues.cards),
      ),
    );
    try {
      final cards = colleagueCards(await _repository.colleagues());
      _emit(
        state.copyWith(
          colleagues: ContactsSection(cards: cards, loading: false),
        ),
      );
    } catch (e) {
      _emit(
        state.copyWith(
          colleagues: ContactsSection(
            cards: state.colleagues.cards,
            loading: false,
            error: userErrorText(e),
          ),
        ),
      );
    }
  }

  Future<void> openClients() async {
    if (_clientsOpened) return;
    _clientsOpened = true;
    await loadClients();
  }

  Future<void> loadClients({bool waitForPeople = true}) async {
    if (!state.access.canSeeClients) return;
    final request = ++_request;
    _emit(
      state.copyWith(
        clients: ContactsSection(cards: state.clients.cards),
        loadingPeople: false,
        peopleIncomplete: false,
      ),
    );
    final List<ContactClient> companies;
    try {
      companies = await _repository.clients();
    } catch (e) {
      if (request != _request) return;
      _emit(
        state.copyWith(
          clients: ContactsSection(
            cards: state.clients.cards,
            loading: false,
            error: userErrorText(e),
          ),
        ),
      );
      return;
    }
    if (request != _request) return;
    _showClients(companies, loadingPeople: true);
    final peopleTask = _loadPeople(companies, request);
    if (waitForPeople) {
      await peopleTask;
    } else {
      unawaited(peopleTask);
    }
  }

  void _showClients(
    List<ContactClient> companies, {
    bool? loadingPeople,
    bool? peopleIncomplete,
  }) {
    final filled = [
      for (final company in companies)
        switch (_people[company.id]) {
          final people? => company.withExtra(people),
          null => company,
        },
    ];
    _emit(
      state.copyWith(
        companies: filled,
        clients: ContactsSection(cards: clientCards(filled), loading: false),
        loadingPeople: loadingPeople,
        peopleIncomplete: peopleIncomplete,
      ),
    );
  }

  Future<void> _loadPeople(List<ContactClient> companies, int request) async {
    final queue = [
      for (final company in companies)
        if (!company.archived && company.extra.isEmpty) company.id,
    ].iterator;
    var done = 0;
    var incomplete = false;
    var stopped = false;

    Future<void> worker() async {
      while (!stopped && !isClosed && request == _request && queue.moveNext()) {
        final id = queue.current;
        try {
          final people = await _repository.clientPeople(id);
          if (request != _request) return;
          _people[id] = people;
        } on ServerException {
          incomplete = true;
        } catch (_) {
          incomplete = true;
          stopped = true;
        }
        if (++done % _emitEvery == 0 && request == _request) {
          _showClients(state.companies);
        }
      }
    }

    await Future.wait([for (var i = 0; i < _parallelRequests; i++) worker()]);
    if (request != _request) return;
    _showClients(
      state.companies,
      loadingPeople: false,
      peopleIncomplete: incomplete,
    );
  }

  Future<String?> addPerson(String clientId, ClientPersonDraft draft) async {
    try {
      final person = await _repository.addClientPerson(clientId, draft);
      final known = state.companies
          .where((c) => c.id == clientId)
          .expand((c) => c.extra);
      _people[clientId] = [
        for (final p in known)
          if (p.id != person.id) p,
        person,
      ];
      _showClients(state.companies);
      return null;
    } catch (e) {
      return userErrorText(e);
    }
  }
}
