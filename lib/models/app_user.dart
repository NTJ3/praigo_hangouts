/// Authenticated user identity (either email/password or anonymous guest).
class AppUser {
  const AppUser({
    required this.id,
    this.email,
    required this.isGuest,
  });

  final String id;
  final String? email;
  final bool isGuest;

  AppUser copyWith({
    String? id,
    String? email,
    bool? isGuest,
  }) {
    return AppUser(
      id: id ?? this.id,
      email: email ?? this.email,
      isGuest: isGuest ?? this.isGuest,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppUser &&
        other.id == id &&
        other.email == email &&
        other.isGuest == isGuest;
  }

  @override
  int get hashCode => Object.hash(id, email, isGuest);
}
