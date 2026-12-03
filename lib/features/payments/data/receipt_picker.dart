import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

/// Dekontun nereden seçileceği.
enum ReceiptSource {
  camera('Fotoğraf çek'),
  gallery('Galeriden seç'),
  pdf('PDF seç');

  const ReceiptSource(this.label);

  final String label;
}

/// Dekont dosyasını seçer ve baytlarını döndürür (vazgeçilirse `null`).
/// Testlerde sahte bir seçiciyle değiştirilir.
abstract class ReceiptPicker {
  Future<Uint8List?> pick(ReceiptSource source);
}

/// Cihazın kamerası / galerisi (`image_picker`) ve dosyaları
/// (`file_picker`) ile çalışan seçici.
///
/// Fotoğraflar seçilirken küçültülür (en fazla 1600 px, %70 kalite);
/// böylece dekont genellikle 200–400 KB olur ve 700 KB sınırının altında
/// kalır.
class DeviceReceiptPicker implements ReceiptPicker {
  DeviceReceiptPicker({ImagePicker? imagePicker})
    : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;

  @override
  Future<Uint8List?> pick(ReceiptSource source) async {
    switch (source) {
      case ReceiptSource.camera:
      case ReceiptSource.gallery:
        final XFile? image = await _imagePicker.pickImage(
          source: source == ReceiptSource.camera
              ? ImageSource.camera
              : ImageSource.gallery,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 70,
        );
        return image?.readAsBytes();
      case ReceiptSource.pdf:
        final PlatformFile? file = await FilePicker.pickFile(
          dialogTitle: 'Dekont PDF\'ini seçin',
          type: FileType.custom,
          allowedExtensions: const ['pdf'],
        );
        return file?.readAsBytes();
    }
  }
}
