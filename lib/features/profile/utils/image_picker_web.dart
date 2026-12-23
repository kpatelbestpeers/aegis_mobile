// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:async';

class PlatformImagePicker {
  static Future<String?> pickImageAsBase64({int maxDimension = 1024}) async {
    final completer = Completer<String?>();
    final input = html.FileUploadInputElement()..accept = 'image/*';
    input.click();

    input.onChange.listen((event) {
      final files = input.files;
      if (files == null || files.isEmpty) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files[0];
      final reader = html.FileReader();
      reader.readAsDataUrl(file);
      reader.onLoadEnd.listen((event) async {
        final rawDataUrl = reader.result as String?;
        if (rawDataUrl == null) {
          if (!completer.isCompleted) completer.complete(null);
          return;
        }
        if (rawDataUrl.length > 240000 && !rawDataUrl.startsWith('data:image/gif')) {
          final compressed = await _compressDataUrl(rawDataUrl, maxDimension: maxDimension);
          if (!completer.isCompleted) completer.complete(compressed ?? rawDataUrl);
        } else {
          if (!completer.isCompleted) completer.complete(rawDataUrl);
        }
      });
      reader.onError.listen((event) {
        if (!completer.isCompleted) completer.complete(null);
      });
    });

    return completer.future;
  }

  static Future<String?> pickVideoAsBase64({int maxBytes = 24 * 1024 * 1024}) async {
    final completer = Completer<String?>();
    final input = html.FileUploadInputElement()..accept = 'video/*';
    input.click();

    input.onChange.listen((event) {
      final files = input.files;
      if (files == null || files.isEmpty) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files[0];
      if (file.size > maxBytes) {
        if (!completer.isCompleted) completer.complete('ERROR:TOO_LARGE');
        return;
      }
      final reader = html.FileReader();
      reader.readAsDataUrl(file);
      reader.onLoadEnd.listen((event) {
        if (!completer.isCompleted) completer.complete(reader.result as String?);
      });
      reader.onError.listen((event) {
        if (!completer.isCompleted) completer.complete(null);
      });
    });

    return completer.future;
  }

  static Future<String?> _compressDataUrl(String dataUrl, {int maxDimension = 1024}) async {
    final completer = Completer<String?>();
    final img = html.ImageElement();
    img.onLoad.listen((_) {
      try {
        int width = img.naturalWidth;
        int height = img.naturalHeight;
        if (width <= 0 || height <= 0) {
          completer.complete(null);
          return;
        }
        if (width > maxDimension || height > maxDimension) {
          if (width >= height) {
            height = (height * maxDimension / width).round();
            width = maxDimension;
          } else {
            width = (width * maxDimension / height).round();
            height = maxDimension;
          }
        }
        final canvas = html.CanvasElement(width: width, height: height);
        final ctx = canvas.context2D;
        ctx.drawImageScaled(img, 0, 0, width, height);
        final compressed = canvas.toDataUrl('image/jpeg', 0.82);
        completer.complete(compressed);
      } catch (_) {
        completer.complete(null);
      }
    });
    img.onError.listen((_) {
      if (!completer.isCompleted) completer.complete(null);
    });
    img.src = dataUrl;
    return completer.future;
  }
}
