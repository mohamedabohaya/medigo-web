/// Translates the backend's DoctorProfile JSON shape (see
/// backend/prisma/schema.prisma) into the legacy field names the existing
/// screens (doctor_details_screen.dart, confirm_screen.dart, ...) already
/// read — so those screens keep working unmodified while only the data
/// *source* moves from Firestore to the real API. A field the backend
/// doesn't track yet (visitorsCount, availableTimes, clinicImages) is left
/// out; every downstream screen already falls back gracefully when a key
/// is missing.
Map<String, dynamic> adaptDoctorProfile(Map<String, dynamic> api) {
  final clinicAddressParts = [
    api['clinicStreet'],
    api['clinicArea'],
    api['clinicCity'],
  ].whereType<String>().where((s) => s.trim().isNotEmpty).toList();

  return {
    'id': api['id'],
    'doctorId': api['id'],
    'name': (api['user'] as Map?)?['name'] ?? 'دكتور',
    'mainSpecialty': api['specialty'] ?? '',
    'subSpecialties': api['subSpecialty'] ?? '',
    'about': api['bio'] ?? '',
    'fullAddress': clinicAddressParts.join('، '),
    'price': api['price'],
    'ratingAvg': num.tryParse('${api['ratingAvg'] ?? 0}') ?? 0,
    'ratingCount': api['ratingCount'] ?? 0,
  };
}

List<Map<String, dynamic>> adaptDoctorList(List<dynamic> apiItems) {
  return apiItems
      .map((e) => adaptDoctorProfile(e as Map<String, dynamic>))
      .toList();
}
