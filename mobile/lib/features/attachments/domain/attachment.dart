class Attachment {
  final String id;
  final String ownerType;
  final String ownerId;
  final String originalFilename;
  final String mimeType;
  final int sizeBytes;

  const Attachment({
    required this.id,
    required this.ownerType,
    required this.ownerId,
    required this.originalFilename,
    required this.mimeType,
    required this.sizeBytes,
  });

  factory Attachment.fromJson(Map<String, dynamic> json) => Attachment(
        id: json['id'] as String,
        ownerType: json['owner_type'] as String,
        ownerId: json['owner_id'] as String,
        originalFilename: json['original_filename'] as String,
        mimeType: json['mime_type'] as String,
        sizeBytes: json['size_bytes'] as int,
      );
}
