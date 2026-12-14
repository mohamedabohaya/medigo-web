/// Translates the backend's DoctorProfile JSON shape (see
/// backend/prisma/schema.prisma) into the legacy field names the existing
/// screens (doctor_details_screen.dart, confirm_screen.dart, ...) already
/// read — so those screens keep working unmodified while only the data
/// *source* moves from Firestore to the real API. Every downstream screen
/// already falls back gracefully when a key is missing.
Map<String, dynamic> adaptDoctorProfile(Map<String, dynamic> api) {
  final clinicAddressParts = [
    api['clinicStreet'],
    api['clinicArea'],
    api['clinicCity'],
  ].whereType<String>().where((s) => s.trim().isNotEmpty).toList();

  final displayName = (api['displayName'] as String?)?.trim();
  final name = (displayName != null && displayName.isNotEmpty)
      ? displayName
      : ((api['user'] as Map?)?['name'] ?? 'دكتور');

  return {
    'id': api['id'],
    'doctorId': api['id'],
    'name': name,
    'mainSpecialty': api['specialty'] ?? '',
    'subSpecialties': api['subSpecialty'] ?? '',
    'about': api['bio'] ?? '',
    'clinicName': api['clinicName'] ?? '',
    'fullAddress': clinicAddressParts.join('، '),
    'price': api['price'],
    'clinicVisitPrice': api['price'],
    'homeVisitPrice': api['priceHomeVisit'] ?? api['price'],
    'phonePrice': api['pricePhoneConsult'] ?? api['price'],
    'waitingTime': api['waitingTime'] ?? '',
    'bankPalestineNumber': api['bankPalestineNumber'] ?? '',
    'jawwalPayNumber': api['jawwalPayNumber'] ?? '',
    'clinicVisit': api['offersClinicVisit'] == true,
    'homeVisit': api['offersHomeVisit'] == true,
    'phoneCall': api['offersPhoneConsult'] == true,
    'personalImage': api['personalImage'],
    'clinicImages': api['clinicImages'] ?? [],
    'availableTimes': api['availableTimes'] ?? [],
    'ratingAvg': num.tryParse('${api['ratingAvg'] ?? 0}') ?? 0,
    'ratingCount': api['ratingCount'] ?? 0,
  };
}

List<Map<String, dynamic>> adaptDoctorList(List<dynamic> apiItems) {
  return apiItems
      .map((e) => adaptDoctorProfile(e as Map<String, dynamic>))
      .toList();
}
