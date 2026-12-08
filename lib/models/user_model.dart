// Chức năng: Mô hình dữ liệu người dùng, ánh xạ từ bảng users trên PocketBase

import 'package:pocketbase/pocketbase.dart';
import '../core/constants/pb_schema.dart';

class UserModel {
  final String id;
  final String username;
  final String email;
  final String name;
  final String avatar;

  const UserModel({
    required this.id,
    required this.username,
    required this.email,
    required this.name,
    required this.avatar,
  });

  // Tên hiển thị trên màn hình Home/Cài đặt (ưu tiên name -> username -> email)
  String get displayName {
    if (name.trim().isNotEmpty) return name.trim();
    if (username.trim().isNotEmpty) return username.trim();
    if (email.contains('@')) return email.split('@').first;
    return 'Người dùng';
  }

  // Tạo UserModel từ RecordModel của PocketBase
  factory UserModel.fromRecord(RecordModel record) {
    return UserModel(
      id: record.id,
      username: record.getStringValue(UserFields.username),
      email: record.getStringValue(UserFields.email),
      name: record.getStringValue(UserFields.name),
      avatar: record.getStringValue(UserFields.avatar),
    );
  }
}
