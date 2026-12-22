class TtClient {
  const TtClient({required this.id, required this.name});
  final String id;
  final String name;
}

class TtProject {
  const TtProject({required this.id, required this.name, this.code});
  final String id;
  final String name;
  final String? code;

  String get label =>
      (code != null && code!.trim().isNotEmpty) ? '$code · $name' : name;
}

class TtTask {
  const TtTask({
    required this.id,
    required this.projectId,
    required this.name,
    required this.billableByDefault,
    required this.billingMode,
    this.defaultBillableRate,
    this.flatFeeAmount,
    this.flatFeeCurrency,
  });

  final String id;
  final String projectId;
  final String name;
  final bool billableByDefault;
  final String billingMode;
  final num? defaultBillableRate;
  final num? flatFeeAmount;
  final String? flatFeeCurrency;

  bool get isFlatFee => billingMode == 'flat_fee';
}

class TtExpenseCategory {
  const TtExpenseCategory({
    required this.id,
    required this.clientId,
    required this.name,
    required this.hasUnitPrice,
    required this.isArchived,
    required this.deletable,
    this.sortOrder,
    this.usageCount = 0,
  });

  final String id;
  final String clientId;
  final String name;
  final bool hasUnitPrice;
  final bool isArchived;
  final bool deletable;
  final int? sortOrder;
  final int usageCount;
}

class TtTeam {
  const TtTeam({
    required this.id,
    required this.name,
    required this.partnerAuthUserId,
    required this.memberAuthUserIds,
    required this.isArchived,
    this.partnerDisplayName,
  });

  final String id;
  final String name;
  final int partnerAuthUserId;
  final List<int> memberAuthUserIds;
  final bool isArchived;
  final String? partnerDisplayName;
}

class TtOrgUser {
  const TtOrgUser({
    required this.authUserId,
    required this.email,
    this.displayName,
    this.role,
  });

  final int authUserId;
  final String email;
  final String? displayName;
  final String? role;

  String get label {
    final n = (displayName ?? '').trim();
    if (n.isNotEmpty) return n;
    return email;
  }

  bool get isPartner {
    final r = (role ?? '').toLowerCase();
    return r.contains('партнер') || r.contains('partner');
  }
}

class CreateTtTaskInput {
  const CreateTtTaskInput({
    required this.name,
    this.defaultBillableRate,
    this.billableByDefault = true,
    this.billingMode = 'hourly',
    this.flatFeeAmount,
    this.flatFeeCurrency,
  });

  final String name;
  final num? defaultBillableRate;
  final bool billableByDefault;
  final String billingMode;
  final num? flatFeeAmount;
  final String? flatFeeCurrency;
}

class PatchTtTaskInput {
  const PatchTtTaskInput({
    this.name,
    this.defaultBillableRate,
    this.billableByDefault,
    this.billingMode,
    this.flatFeeAmount,
    this.flatFeeCurrency,
  });

  final String? name;
  final num? defaultBillableRate;
  final bool? billableByDefault;
  final String? billingMode;
  final num? flatFeeAmount;
  final String? flatFeeCurrency;
}

class CreateTtExpenseCategoryInput {
  const CreateTtExpenseCategoryInput({
    required this.name,
    this.hasUnitPrice = false,
    this.sortOrder,
  });

  final String name;
  final bool hasUnitPrice;
  final int? sortOrder;
}

class PatchTtExpenseCategoryInput {
  const PatchTtExpenseCategoryInput({
    this.name,
    this.hasUnitPrice,
    this.isArchived,
    this.sortOrder,
  });

  final String? name;
  final bool? hasUnitPrice;
  final bool? isArchived;
  final int? sortOrder;
}

class CreateTtTeamInput {
  const CreateTtTeamInput({
    required this.name,
    required this.partnerAuthUserId,
    required this.memberAuthUserIds,
  });

  final String name;
  final int partnerAuthUserId;
  final List<int> memberAuthUserIds;
}

class PatchTtTeamInput {
  const PatchTtTeamInput({
    this.name,
    this.partnerAuthUserId,
    this.memberAuthUserIds,
    this.isArchived,
  });

  final String? name;
  final int? partnerAuthUserId;
  final List<int>? memberAuthUserIds;
  final bool? isArchived;
}
