/// Translates the backend's Appointment/Question JSON into the legacy
/// field names doctor_dashboard_screen.dart and
/// doctor_appointment_details_screen.dart already read — mirrors
/// doctor_adapter.dart's approach for the patient-facing screens.
const Map<String, String> _serviceTypeToLegacy = {
  'CLINIC_VISIT': 'clinic',
  'HOME_VISIT': 'home',
  'PHONE_CONSULT': 'phone',
};

const Map<String, String> _statusToLegacy = {
  'PENDING': 'booked',
  'CONFIRMED': 'booked',
  'DONE': 'done',
  'CANCELLED': 'cancelled',
};

int? _ageFrom(dynamic birthDate) {
  final d = DateTime.tryParse(birthDate?.toString() ?? '');
  if (d == null) return null;
  final now = DateTime.now();
  var age = now.year - d.year;
  if (now.month < d.month || (now.month == d.month && now.day < d.day)) age--;
  return age;
}

String _genderToArabic(dynamic gender) {
  if (gender == 'MALE') return 'ذكر';
  if (gender == 'FEMALE') return 'أنثى';
  return 'غير محدد';
}

Map<String, dynamic> adaptAppointmentForDoctor(Map<String, dynamic> api) {
  final scheduledAt =
      DateTime.tryParse(api['scheduledAt']?.toString() ?? '')?.toLocal();
  final createdAt = DateTime.tryParse(api['createdAt']?.toString() ?? '');
  final patient = api['patient'] as Map?;
  // A PHONE_CONSULT booking may be on behalf of someone other than the
  // account holder, so its own patientAge/patientGender (when present)
  // take priority over the account's profile.
  final age = api['patientAge'] ?? _ageFrom(patient?['birthDate']);

  final addressParts = [
    api['addressStreet'],
    api['addressArea'],
    api['addressCity'],
  ].whereType<String>().where((s) => s.trim().isNotEmpty).toList();

  return {
    'id': api['id'],
    'patientName': patient?['name'] ?? 'مريض',
    // A PHONE_CONSULT booking's own contact number (the one the doctor
    // actually calls/video-links) takes priority over the account's phone,
    // same reasoning as patientAge/patientGender above.
    'patientPhone': api['patientPhone'] ?? patient?['phone'] ?? '',
    'patientAge': age?.toString() ?? '',
    'patientGender': _genderToArabic(api['patientGender'] ?? patient?['gender']),
    'serviceType': _serviceTypeToLegacy[api['serviceType']] ?? 'clinic',
    'status': _statusToLegacy[api['status']] ?? 'booked',
    'appointmentDate': scheduledAt == null
        ? ''
        : '${scheduledAt.day}/${scheduledAt.month}/${scheduledAt.year}',
    'date': scheduledAt == null
        ? ''
        : '${scheduledAt.hour.toString().padLeft(2, '0')}:${scheduledAt.minute.toString().padLeft(2, '0')}',
    'patientAddress': addressParts.join('، '),
    'price': (api['transaction'] as Map?)?['total']?.toString() ?? '',
    'callType': api['callType'] ?? '',
    'symptoms': api['symptoms'] ?? '',
    'paymentAttachment': api['paymentAttachment'] ?? '',
    'createdAtDateTime': createdAt,
  };
}

List<Map<String, dynamic>> adaptAppointmentListForDoctor(List<dynamic> items) {
  return items
      .map((e) => adaptAppointmentForDoctor(e as Map<String, dynamic>))
      .toList();
}

// The mirror of adaptAppointmentForDoctor for the patient-facing screens
// (appoitment_screen.dart, patient_booking_details_screen.dart) — same
// backend Appointment shape, the other side of the booking.
Map<String, dynamic> adaptAppointmentForPatient(Map<String, dynamic> api) {
  final scheduledAt =
      DateTime.tryParse(api['scheduledAt']?.toString() ?? '')?.toLocal();
  final createdAt = DateTime.tryParse(api['createdAt']?.toString() ?? '');
  final doctor = api['doctor'] as Map?;
  final rating = api['rating'] as Map?;
  final doctorDisplayName = (doctor?['displayName'] as String?)?.trim();
  final doctorName = (doctorDisplayName != null && doctorDisplayName.isNotEmpty)
      ? doctorDisplayName
      : ((doctor?['user'] as Map?)?['name'] ?? 'دكتور');

  final clinicAddressParts = [
    doctor?['clinicStreet'],
    doctor?['clinicArea'],
    doctor?['clinicCity'],
  ].whereType<String>().where((s) => s.trim().isNotEmpty).toList();

  final patientAddressParts = [
    api['addressStreet'],
    api['addressArea'],
    api['addressCity'],
  ].whereType<String>().where((s) => s.trim().isNotEmpty).toList();

  return {
    'id': api['id'],
    'doctorId': api['doctorId'],
    'doctorName': doctorName,
    'doctorSpecialty': doctor?['specialty'] ?? 'تخصص عام',
    'serviceType': _serviceTypeToLegacy[api['serviceType']] ?? 'clinic',
    'status': _statusToLegacy[api['status']] ?? 'booked',
    'appointmentDate': scheduledAt == null
        ? ''
        : '${scheduledAt.day}/${scheduledAt.month}/${scheduledAt.year}',
    'date': scheduledAt == null
        ? ''
        : '${scheduledAt.hour.toString().padLeft(2, '0')}:${scheduledAt.minute.toString().padLeft(2, '0')}',
    'location': clinicAddressParts.join('، '),
    'patientAddress': patientAddressParts.join('، '),
    'price': (api['transaction'] as Map?)?['total']?.toString() ?? '',
    'finalAmount': (api['transaction'] as Map?)?['total']?.toString() ?? '',
    'rated': rating != null,
    'rating': rating?['score'] ?? 0,
    'createdAtDateTime': createdAt,
  };
}

List<Map<String, dynamic>> adaptAppointmentListForPatient(List<dynamic> items) {
  return items
      .map((e) => adaptAppointmentForPatient(e as Map<String, dynamic>))
      .toList();
}

Map<String, dynamic> adaptQuestionForDoctor(Map<String, dynamic> api) {
  return {
    ...api,
    'patientName': api['patientName'] ?? 'مريض',
    'question': api['title'] ?? api['description'] ?? 'سؤال طبي',
    'answer': api['answer'] ?? '',
    'status': api['status'] == 'answered' ? 'answered' : 'waiting',
  };
}

List<Map<String, dynamic>> adaptQuestionListForDoctor(List<dynamic> items) {
  return items
      .map((e) => adaptQuestionForDoctor(e as Map<String, dynamic>))
      .toList();
}
