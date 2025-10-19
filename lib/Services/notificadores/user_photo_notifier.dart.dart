import 'dart:typed_data';
import 'package:flutter/foundation.dart';

class UserPhotoNotifier extends ValueNotifier<Uint8List?> {
  UserPhotoNotifier() : super(null);
}

final userPhotoNotifier = UserPhotoNotifier();