class User {
  final String id;
  final String email;
  final String fullName;
  final bool isEmailVerified;
  final String preferredLanguage;
  final String preferredCalendar;
  final String theme;

  const User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.isEmailVerified,
    required this.preferredLanguage,
    required this.preferredCalendar,
    required this.theme,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        email: json['email'] as String,
        fullName: json['full_name'] as String,
        isEmailVerified: json['is_email_verified'] as bool,
        preferredLanguage: json['preferred_language'] as String,
        preferredCalendar: json['preferred_calendar'] as String,
        theme: json['theme'] as String,
      );
}
