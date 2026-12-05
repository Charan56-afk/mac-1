import 'package:file_picker/file_picker.dart';
import 'package:flutter_application_1/services/video_duration_helper_stub.dart'
    if (dart.library.html) 'video_duration_helper_web.dart'
    if (dart.library.io) 'video_duration_helper_mobile.dart';

/// Gets the duration of a video file.
/// Works on both mobile/desktop (using file paths) and web (using bytes blobs).
Future<Duration> getVideoDuration(PlatformFile file) {
  return getVideoDurationImpl(file);
}
