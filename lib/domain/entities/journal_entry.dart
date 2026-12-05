class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.content,
    required this.occurredAt,
    this.eventID,
    this.assetID,
    this.obligationID,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String content;
  final int occurredAt;
  final String? eventID;
  final String? assetID;
  final String? obligationID;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  JournalEntry copyWith({
    String? id,
    String? content,
    int? occurredAt,
    String? Function()? eventID,
    String? Function()? assetID,
    String? Function()? obligationID,
    int? createdAt,
    int? updatedAt,
    int? Function()? deletedAt,
  }) {
    return JournalEntry(
      id: id ?? this.id,
      content: content ?? this.content,
      occurredAt: occurredAt ?? this.occurredAt,
      eventID: eventID != null ? eventID() : this.eventID,
      assetID: assetID != null ? assetID() : this.assetID,
      obligationID: obligationID != null ? obligationID() : this.obligationID,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is JournalEntry &&
            runtimeType == other.runtimeType &&
            id == other.id &&
            content == other.content &&
            occurredAt == other.occurredAt &&
            eventID == other.eventID &&
            assetID == other.assetID &&
            obligationID == other.obligationID &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt &&
            deletedAt == other.deletedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        content,
        occurredAt,
        eventID,
        assetID,
        obligationID,
        createdAt,
        updatedAt,
        deletedAt,
      );
}
