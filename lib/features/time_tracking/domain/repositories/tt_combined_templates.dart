import '../entities/tt_combined_invoice.dart';

abstract interface class TtCombinedTemplates {
  List<CombinedTemplate> read();

  Future<void> write(List<CombinedTemplate> templates);
}
