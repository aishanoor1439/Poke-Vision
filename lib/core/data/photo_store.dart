import 'dart:io';
import 'dart:isolate';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Keeps a small permanent copy of each photo inside the app's own folder.
class PhotoStore {
  static Future<String> save(String sourcePath) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/finds');
    if (!await folder.exists()) await folder.create(recursive: true);
    final dest = '${folder.path}/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await Isolate.run(() => _resizeAndSave(sourcePath, dest));
    return dest;
  }

  static void _resizeAndSave(String src, String dest) {
    final bytes = File(src).readAsBytesSync();
    var image = img.decodeImage(bytes);
    if (image == null) {
      File(src).copySync(dest);
      return;
    }
    image = img.bakeOrientation(image);
    final small = image.width >= image.height
        ? img.copyResize(image, width: 640)
        : img.copyResize(image, height: 640);
    File(dest).writeAsBytesSync(img.encodeJpg(small, quality: 85));
  }

  static Future<void> deleteAll() async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/finds');
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}