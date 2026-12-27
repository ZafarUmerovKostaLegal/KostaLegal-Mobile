import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/files/file_device.dart';
import '../../../core/widgets/app_controls.dart';
import '../../admin/domain/admin_logic.dart';
import '../../admin/domain/admin_models.dart';
import '../../admin/presentation/admin_ui.dart';
import '../../contacts/domain/contacts_logic.dart';
import '../../inventory/domain/inventory_repository.dart';
import '../domain/hr_repository.dart';

Future<Uint8List> _readFile(String path) => File(path).readAsBytes();

class HrEnv {
  HrEnv({
    required this.repository,
    required this.inventory,
    this.device = const PlatformFileDevice(),
    this.readFile = _readFile,
    this.now = DateTime.now,
  }) : photos = HrPhotos(repository);

  final HrRepository repository;
  final InventoryRepository inventory;
  final FileDevice device;
  final Future<Uint8List> Function(String path) readFile;
  final DateTime Function() now;
  final HrPhotos photos;
}

class HrPhotos {
  HrPhotos(this._repository);

  static const _parallel = 4;
  static const _limit = 80;

  final HrRepository _repository;
  final _ready = <(int, String), Uint8List>{};
  final _loading = <(int, String), Future<Uint8List?>>{};
  final _waiting = Queue<Completer<void>>();
  int _active = 0;

  Uint8List? ready(int userId, String version) => _ready[(userId, version)];

  Future<Uint8List?> load(int userId, String version) {
    final key = (userId, version);
    final ready = _ready[key];
    if (ready != null) return Future.value(ready);
    return _loading[key] ??= _fetch(key);
  }

  Future<Uint8List?> _fetch((int, String) key) async {
    if (_active >= _parallel) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    } else {
      _active++;
    }
    try {
      final bytes = await _repository.photo(key.$1, key.$2);
      if (bytes.isEmpty) return null;
      _ready[key] = bytes;
      if (_ready.length > _limit) _ready.remove(_ready.keys.first);
      return bytes;
    } catch (_) {
      return null;
    } finally {
      _loading.remove(key);
      if (_waiting.isEmpty) {
        _active--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }
}

class HrPhoto extends StatefulWidget {
  const HrPhoto({
    super.key,
    required this.photos,
    required this.user,
    required this.version,
    this.size = 52,
    this.hero = false,
    this.onMissing,
  });

  final HrPhotos photos;
  final AdminUser user;
  final String? version;
  final double size;
  final bool hero;
  final VoidCallback? onMissing;

  @override
  State<HrPhoto> createState() => _HrPhotoState();
}

class _HrPhotoState extends State<HrPhoto> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(HrPhoto old) {
    super.didUpdateWidget(old);
    if (old.user.id != widget.user.id || old.version != widget.version) _load();
  }

  Future<void> _load() async {
    final version = widget.version;
    final id = widget.user.id;
    if (version == null) {
      _bytes = null;
      return;
    }
    _bytes = widget.photos.ready(id, version);
    if (_bytes != null) return;
    final bytes = await widget.photos.load(id, version);
    if (!mounted || version != widget.version || id != widget.user.id) return;
    if (bytes == null) widget.onMissing?.call();
    setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (!widget.hero) {
      final initials = AdminAvatar(user: widget.user, size: widget.size);
      if (bytes == null) return initials;
      return ExcludeSemantics(
        child: ClipOval(
          child: Image.memory(
            bytes,
            width: widget.size,
            height: widget.size,
            fit: BoxFit.cover,
            cacheWidth: (widget.size * 3).round(),
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => initials,
          ),
        ),
      );
    }
    final picture = widget.user.picture ?? '';
    final fallback = _Initials(user: widget.user);
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: bytes != null
          ? Image.memory(
              bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => fallback,
            )
          : picture.startsWith('https://')
          ? Image.network(
              picture,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
              frameBuilder: (_, child, frame, _) =>
                  frame == null ? fallback : child,
            )
          : fallback,
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ColoredBox(
      color: HSLColor.fromAHSL(1, contactHue(user.title), 0.3, 0.45).toColor(),
      child: Center(
        child: Text(
          userInitials(user),
          textScaler: TextScaler.noScaling,
          style: const TextStyle(
            fontSize: 52,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );
}

String hrDate(DateTime? date) =>
    date == null ? '—' : DateFormat('d MMMM yyyy', 'ru').format(date.toLocal());

String hrPosition(AdminUser user) => user.position ?? 'Должность не указана';

String hrRole(AdminUser user) => user.role.isEmpty ? 'Сотрудник' : user.role;

class HrRoleTag extends StatelessWidget {
  const HrRoleTag({super.key, required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) =>
      AppTag(label: hrRole(user), color: roleColor(user.role));
}
