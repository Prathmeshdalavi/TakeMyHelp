/// An answer of `GET /bookings/{id}/tracking`.
Map<String, dynamic> answer({String status = 'ASSIGNED'}) => {
  'assignmentId': 'a1',
  'status': status,
  'home': {'latitude': 19.03, 'longitude': 73.02},
  'sharing': false,
  'position': null,
  'helper': {'firstName': 'Asha', 'rating': 4.8},
};
