class CreateTicketInput {
  const CreateTicketInput({
    required this.theme,
    required this.description,
    required this.category,
    required this.priority,
    this.attachmentPath,
    this.attachmentFileName,
  });

  final String theme;
  final String description;
  final String category;
  final String priority;
  final String? attachmentPath;
  final String? attachmentFileName;
}

class UpdateTicketInput {
  const UpdateTicketInput({
    this.theme,
    this.description,
    this.category,
    this.priority,
    this.status,
    this.clearAttachment = false,
    this.attachmentPath,
    this.attachmentFileName,
  });

  final String? theme;
  final String? description;
  final String? category;
  final String? priority;
  final String? status;
  final bool clearAttachment;
  final String? attachmentPath;
  final String? attachmentFileName;

  bool get hasAttachmentFile =>
      attachmentPath != null && attachmentPath!.isNotEmpty;

  bool get isEmpty =>
      theme == null &&
      description == null &&
      category == null &&
      priority == null &&
      status == null &&
      !clearAttachment &&
      !hasAttachmentFile;
}
