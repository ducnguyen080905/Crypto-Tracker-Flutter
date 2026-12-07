class UserModel {
  String? uid;
  String? email;
  String? firstName;
  String? secondName;

  UserModel({this.uid, this.email, this.firstName, this.secondName});

  // receiving data from server
  factory UserModel.fromMap(dynamic map) {
    if (map is! Map) return UserModel();
    return UserModel(
      uid: map['uid']?.toString(),
      email: map['email']?.toString(),
      firstName: map['firstName']?.toString(),
      secondName: map['secondName']?.toString(),
    );
  }

  // sending data to our server
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'firstName': firstName,
      'secondName': secondName,
    };
  }
}