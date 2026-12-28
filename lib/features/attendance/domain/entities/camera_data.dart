import 'package:equatable/equatable.dart';

class CameraStatus extends Equatable {
  const CameraStatus({
    this.total = 0,
    this.from,
    this.to,
    this.polling = true,
    this.lastPoll,
    this.pollError,
    this.loading = false,
    this.loadError,
    this.loaded = 0,
    this.silentCameras = 0,
  });

  final int total;
  final DateTime? from;
  final DateTime? to;
  final bool polling;
  final DateTime? lastPoll;
  final String? pollError;
  final bool loading;
  final String? loadError;
  final int loaded;
  final int silentCameras;

  @override
  List<Object?> get props => [
    total,
    from,
    to,
    polling,
    lastPoll,
    pollError,
    loading,
    loadError,
    loaded,
    silentCameras,
  ];
}

class CameraImport extends Equatable {
  const CameraImport({
    this.mapped = 0,
    this.stored = 0,
    this.from,
    this.to,
    this.unmapped = const [],
  });

  final int mapped;
  final int stored;
  final DateTime? from;
  final DateTime? to;
  final List<String> unmapped;

  @override
  List<Object?> get props => [mapped, stored, from, to, unmapped];
}
