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

Map<String, dynamic> adaptAppointmentForDoctor(Map<String, dynamic> api) {
  final scheduledAt =
      DateTime.tryParse(api['scheduledAt']?.toString() ?? '')?.toLocal();
  final createdAt = DateTime.tryParse(api['createdAt']?.toString() ?? '');

  final addressParts = [
    api['addressStreet'],
    api['addressArea'],
    api['addressCity'],
  ].whereType<String>().where((s) => s.trim().isNotEmpty).toList();

  return {
    'id': api['id'],
    'patientName': (api['patient'] as Map?)?['name'] ?? 'مريض',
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
    'createdAtDateTime': createdAt,
  };
}

List<Map<String, dynamic>> adaptAppointmentListForDoctor(List<dynamic> items) {
  return items
      .map((e) => adaptAppointmentForDoctor(e as Map<String, dynamic>))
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
