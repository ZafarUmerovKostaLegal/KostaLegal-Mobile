import '../../../core/auth/org_roles.dart';
import '../../auth/domain/entities/user.dart';
import 'corr_models.dart';

const corrPageSize = 20;
const corrFileLimit = 15 * 1024 * 1024;
const corrCommentLimit = 4000;
const corrSignedExtensions = [
  'pdf',
  'jpg',
  'jpeg',
  'png',
  'webp',
  'heic',
  'heif',
];

String corrYmd(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${_two(day.month)}-${_two(day.day)}';

String corrDate(DateTime? day) =>
    day == null ? '—' : '${_two(day.day)}.${_two(day.month)}.${day.year}';

String corrMoment(DateTime? at) =>
    at == null ? '—' : '${corrDate(at)} ${_two(at.hour)}:${_two(at.minute)}';

String _two(int value) => value.toString().padLeft(2, '0');

String corrSize(int bytes) {
  if (bytes <= 0) return '—';
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} МБ';
  }
  final kb = (bytes / 1024).round();
  return '${kb < 1 ? 1 : kb} КБ';
}

String corrNumber(CorrDocument doc) => doc.number.isNotEmpty
    ? doc.number
    : switch (doc.status) {
        CorrStatus.draft => 'Черновик',
        CorrStatus.pendingReview => 'На проверке',
        CorrStatus.rejected => 'Отклонено',
        _ => 'Без номера',
      };

String corrCounterpartyLabel(CorrDirection direction) =>
    direction == CorrDirection.incoming ? 'Отправитель' : 'Получатель';

bool hasCorrAttention(User? user) =>
    hasPartnerAccess(user?.role, user?.position);

bool canManageCorr(User? user) =>
    canAccessAdminPanel(user?.role, user?.position) ||
    isOfficeManagerRole(user?.role);

bool _assigned(CorrDocument doc, User? user) =>
    user != null &&
    (normalizeOrgRoleKey(user.role) == 'главный администратор' ||
        doc.partnerId == user.id && isPartnerOrgRole(user.role, user.position));

bool _mine(CorrDocument doc, User? user) =>
    user != null && doc.responsibleId == user.id;

bool canReviewCorr(CorrDocument doc, User? user) =>
    !doc.incoming &&
    doc.status == CorrStatus.pendingReview &&
    _assigned(doc, user);

bool canAcknowledgeCorr(CorrDocument doc, User? user) =>
    doc.incoming &&
    (doc.status == CorrStatus.fresh || doc.status == CorrStatus.progress) &&
    _assigned(doc, user);

bool canSubmitCorr(CorrDocument doc, User? user) =>
    !doc.incoming &&
    (doc.status == CorrStatus.draft || doc.status == CorrStatus.rejected) &&
    _mine(doc, user);

bool canSignCorr(CorrDocument doc, User? user) =>
    !doc.incoming &&
    doc.status == CorrStatus.awaitingSignature &&
    (_mine(doc, user) || user != null && canManageCorr(user));

List<CorrTab> corrTabs(User? user) => [
  for (final tab in CorrTab.values)
    if (tab != CorrTab.attention || hasCorrAttention(user)) tab,
];

Map<String, String> corrQuery({
  required CorrDirection direction,
  required CorrTab tab,
  required int skip,
  int? userId,
  String search = '',
  CorrFilter filter = const CorrFilter(),
}) {
  final attention = tab == CorrTab.attention && userId != null;
  final partner = attention ? userId : filter.partner?.id;
  final responsible = filter.responsible?.id;
  final (from, to) = (filter.from, filter.to);
  final text = search.trim();
  return {
    'direction': direction.name,
    'skip': '$skip',
    'limit': '$corrPageSize',
    if (attention)
      'status': direction == CorrDirection.outgoing
          ? 'pending_review'
          : 'new,progress,approval',
    if (tab == CorrTab.work) 'statusGroup': 'work',
    if (tab == CorrTab.awaitingSignature) 'status': 'awaiting_signature',
    if (tab == CorrTab.done) 'status': 'done',
    if (partner != null) 'partnerUserId': '$partner',
    if (responsible != null) 'responsibleUserId': '$responsible',
    if (from != null) 'dateFrom': corrYmd(from),
    if (to != null) 'dateTo': corrYmd(to),
    if (filter.types.isNotEmpty)
      'docType': [
        for (final type in CorrDocType.values)
          if (filter.types.contains(type)) type.name,
      ].join(','),
    if (text.isNotEmpty) 'q': text,
  };
}

enum CorrFormKind {
  incoming('Входящее письмо'),
  outgoing('Исходящий документ'),
  review('Письмо на согласование');

  const CorrFormKind(this.title);

  final String title;

  CorrDirection get direction =>
      this == incoming ? CorrDirection.incoming : CorrDirection.outgoing;

  bool get needsPartner => this != outgoing;

  bool get needsFile => this != outgoing;
}

String? corrDraftProblem(CorrDraft draft, CorrFormKind kind) {
  if (kind.needsPartner && draft.partner == null) return 'Выберите партнёра';
  if (draft.counterparty.trim().isEmpty) {
    return kind == CorrFormKind.incoming
        ? 'Укажите отправителя'
        : 'Укажите получателя';
  }
  if (draft.subject.trim().isEmpty) return 'Укажите тему письма';
  if (kind.needsFile && draft.files.isEmpty) {
    return kind == CorrFormKind.incoming
        ? 'Приложите фото или скан документа'
        : 'Приложите файл письма';
  }
  return null;
}

String? corrFileProblem(CorrLocalFile file, {bool signed = false}) {
  if (file.size == 0) return 'Файл «${file.name}» пустой';
  if (file.size > corrFileLimit) {
    return 'Файл «${file.name}» больше 15 МБ';
  }
  if (signed &&
      !corrSignedExtensions.contains(file.name.split('.').last.toLowerCase())) {
    return 'Подписанный скан должен быть PDF или изображением';
  }
  return null;
}

List<CorrPerson> searchCorrPeople(List<CorrPerson> people, String query) {
  final needle = normalizeOrgRoleKey(query);
  return [
    for (final person in people)
      if (normalizeOrgRoleKey(
        '${person.name} ${person.position}',
      ).contains(needle))
        person,
  ];
}
