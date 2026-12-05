// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';

Future<Duration> getVideoDurationImpl(PlatformFile file) async {
  if (file.bytes == null) {
    throw Exception('No file bytes available.');
  }
  final blob = html.Blob([file.bytes]);
  final blobUrl = html.Url.createObjectUrlFromBlob(blob);
  final controller = VideoPlayerController.networkUrl(Uri.parse(blobUrl));
  try {
    await controller.initialize();
    final duration = controller.value.duration;
    return duration;
  } finally {
    await controller.dispose();
    html.Url.revokeObjectUrl(blobUrl);
  }
}
