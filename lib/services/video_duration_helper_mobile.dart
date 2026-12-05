import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';

Future<Duration> getVideoDurationImpl(PlatformFile file) async {
  if (file.path == null) {
    throw Exception('No file path available.');
  }
  final controller = VideoPlayerController.file(File(file.path!));
  try {
    await controller.initialize();
    final duration = controller.value.duration;
    return duration;
  } finally {
    await controller.dispose();
  }
}
