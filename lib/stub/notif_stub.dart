// lib/stub/notif_stub.dart
// Web stub — flutter_local_notifications (not supported on web)

class FlutterLocalNotificationsPlugin {
  Future<bool?> initialize(dynamic settings,
      {dynamic onDidReceiveNotificationResponse,
      dynamic onDidReceiveBackgroundNotificationResponse}) async => true;
  Future<void> show(int id, String? title, String? body,
      dynamic notificationDetails, {String? payload}) async {}
  Future<void> cancel(int id) async {}
  T? resolvePlatformSpecificImplementation<T>() => null;
}

class InitializationSettings {
  final dynamic android;
  final dynamic iOS;
  final dynamic macOS;
  const InitializationSettings({this.android, this.iOS, this.macOS});
}

class AndroidInitializationSettings {
  final String defaultIcon;
  const AndroidInitializationSettings(this.defaultIcon);
}

class DarwinInitializationSettings {
  const DarwinInitializationSettings();
}

class NotificationDetails {
  final dynamic android;
  final dynamic iOS;
  final dynamic macOS;
  const NotificationDetails({this.android, this.iOS, this.macOS});
}

class AndroidNotificationDetails {
  final String channelId;
  final String channelName;
  final Importance? importance;
  final Priority? priority;
  final String? icon;
  final bool? playSound;
  final dynamic sound;
  final dynamic styleInformation;
  const AndroidNotificationDetails(this.channelId, this.channelName,
      {this.importance, this.priority, this.icon, this.playSound, this.sound, this.styleInformation,
       dynamic channelDescription, dynamic largeIcon, dynamic color, bool? enableVibration, bool? ongoing, bool? autoCancel,
       bool? onlyAlertOnce, bool? showWhen, dynamic visibility, dynamic category, bool? silent, String? tag, dynamic actions});
}

class DarwinNotificationDetails {
  final String? sound;
  final bool? presentSound;
  final bool? presentAlert;
  final bool? presentBadge;
  final List<DarwinNotificationAttachment>? attachments;
  const DarwinNotificationDetails({this.sound, this.presentSound, this.presentAlert, this.presentBadge, this.attachments});
}

class DarwinNotificationAttachment {
  final String filePath;
  const DarwinNotificationAttachment(this.filePath);
}

class RawResourceAndroidNotificationSound {
  final String sound;
  const RawResourceAndroidNotificationSound(this.sound);
}

class ByteArrayAndroidBitmap {
  final dynamic data;
  const ByteArrayAndroidBitmap(this.data);
}

class BigTextStyleInformation {
  final String bigText;
  const BigTextStyleInformation(this.bigText, {dynamic contentTitle, dynamic summaryText});
}

class BigPictureStyleInformation {
  final dynamic bigPicture;
  const BigPictureStyleInformation(this.bigPicture,
      {dynamic largeIcon, dynamic contentTitle, dynamic summaryText, bool hideExpandedLargeIcon = false});
}

class AndroidFlutterLocalNotificationsPlugin {
  Future<bool?> requestNotificationsPermission() async => true;
  Future<void> createNotificationChannel(AndroidNotificationChannel channel) async {}
}

class AndroidNotificationChannel {
  final String id;
  final String name;
  final Importance? importance;
  final bool? playSound;
  final String? description;
  final Object? sound;
  const AndroidNotificationChannel(this.id, this.name,
      {this.importance, this.playSound, this.description, this.sound});
}

class Importance {
  final int value;
  const Importance._(this.value);
  static const Importance unspecified = Importance._(-1000);
  static const Importance none        = Importance._(0);
  static const Importance min         = Importance._(1);
  static const Importance low         = Importance._(2);
  static const Importance defaultImportance = Importance._(3);
  static const Importance high        = Importance._(4);
  static const Importance max         = Importance._(5);
}

class Priority {
  final int value;
  const Priority._(this.value);
  static const Priority min     = Priority._(-2);
  static const Priority low     = Priority._(-1);
  static const Priority defaultPriority = Priority._(0);
  static const Priority high    = Priority._(1);
  static const Priority max     = Priority._(2);
}
