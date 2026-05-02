class AppUser {
  final String uid;
  final String email;
  final String? fullName;
  final int? age;
  final String? gender;
  final double? weight;
  final double? height;
  final String? goal;

  AppUser({
    required this.uid,
    required this.email,
    this.fullName,
    this.age,
    this.gender,
    this.weight,
    this.height,
    this.goal,
  });

  factory AppUser.fromMap(Map<String, dynamic> data) {
    return AppUser(
      uid: data['uid'] as String,
      email: data['email'] as String,
      fullName: data['fullName'] as String?,
      age: (data['age'] as num?)?.toInt(),
      gender: data['gender'] as String?,
      weight: (data['weight'] as num?)?.toDouble(),
      height: (data['height'] as num?)?.toDouble(),
      goal: data['goal'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'fullName': fullName,
      'age': age,
      'gender': gender,
      'weight': weight,
      'height': height,
      'goal': goal,
    };
  }
}