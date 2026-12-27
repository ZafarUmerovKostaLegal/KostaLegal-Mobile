import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../admin/presentation/admin_ui.dart';
import '../../../inventory/domain/inventory_models.dart';
import '../../../inventory/presentation/inventory_ui.dart';
import '../bloc/hr_card_cubit.dart';

String _statusLabel(String status) =>
    inventoryStatusFallback
        .where((row) => row.value == status)
        .firstOrNull
        ?.label ??
    status;

class HrEquipmentTab extends StatelessWidget {
  const HrEquipmentTab({super.key, required this.state});

  final HrCardState state;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AppSectionTitle('Закреплённое оборудование'),
      if (state.errors[HrPart.equipment] case final error?)
        AppErrorBanner(error, onRetry: context.read<HrCardCubit>().load)
      else if (state.equipment.isEmpty)
        const AppEmptyState(
          icon: Icons.devices_other_outlined,
          title: 'Оборудования нет',
          text: 'За этим сотрудником ничего не закреплено',
        ),
      for (final item in state.equipment)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: _Item(item)),
    ],
  );
}

class _Item extends StatelessWidget {
  const _Item(this.item);

  final InventoryItem item;

  @override
  Widget build(BuildContext context) {
    final serial = item.serialNumber.trim();
    final same =
        serial.toLowerCase() == item.inventoryNumber.trim().toLowerCase();
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.name, style: adminTitleStyle(context)),
          const SizedBox(height: 3),
          Text(
            serial.isEmpty || same
                ? item.inventoryNumber
                : '${item.inventoryNumber} · S/N $serial',
            style: adminNoteStyle(context),
          ),
          const SizedBox(height: 8),
          inventoryStatusTag(item.status, _statusLabel(item.status)),
        ],
      ),
    );
  }
}
