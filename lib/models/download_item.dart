class DownloadItem {
  final String id;
  final String title;
  final String fileName;
  final String localPath;
  final int fileSize;
  final String downloadedAt;
  final String fileType;
  final int? batchId;
  final String? remoteUrl;

  bool get isDownloaded => localPath.isNotEmpty;

  DownloadItem({
    required this.id,
    required this.title,
    required this.fileName,
    required this.localPath,
    required this.fileSize,
    required this.downloadedAt,
    required this.fileType,
    this.batchId,
    this.remoteUrl,
  });

  factory DownloadItem.fromJson(Map<String, dynamic> json) {
    return DownloadItem(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      fileName: json['file_name'] ?? '',
      localPath: json['local_path'] ?? '',
      fileSize: json['file_size'] ?? 0,
      downloadedAt: json['downloaded_at'] ?? '',
      fileType: json['file_type'] ?? 'pdf',
      batchId: json['batch_id'] != null ? int.tryParse(json['batch_id'].toString()) : null,
      remoteUrl: json['remote_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'file_name': fileName,
    'local_path': localPath,
    'file_size': fileSize,
    'downloaded_at': downloadedAt,
    'file_type': fileType,
    if (batchId != null) 'batch_id': batchId,
    if (remoteUrl != null) 'remote_url': remoteUrl,
  };
}