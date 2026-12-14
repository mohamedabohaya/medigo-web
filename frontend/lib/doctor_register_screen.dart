import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'api_client.dart';
import 'app_image_helper.dart';
import 'doctor_waiting_screen.dart';
import 'format_utils.dart';
import 'responsive.dart';

/// The doctor application form — submitted once, right after sign-up
/// (see doctor_auth_screen.dart), tied to the signed-in account via its
/// login token. Document photos are re-encoded and compressed client-side
/// (maxKb: 300 each, via FormatUtils.compressImageBytes) before being sent
/// as data-url strings, kept well under the request body's size limit
/// (see submit-doctor-request.dto.ts on the backend).
class DoctorRegisterScreen extends StatefulWidget {
  final String? initialName;
  const DoctorRegisterScreen({super.key, this.initialName});

  @override
  State<DoctorRegisterScreen> createState() => _DoctorRegisterScreenState();
}

class _DoctorRegisterScreenState extends State<DoctorRegisterScreen> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController fullName =
      TextEditingController(text: widget.initialName ?? '');
  final nationalId = TextEditingController();
  final birthDate = TextEditingController();
  final specialty = TextEditingController();
  final university = TextEditingController();
  final graduationYear = TextEditingController();
  final licenseNo = TextEditingController();
  final experienceYears = TextEditingController();
  final currentWork = TextEditingController();
  String gender = 'ذكر';
  bool loading = false;

  String? personalPhoto;
  String? nationalIdPhoto;
  String? graduationCertificate;
  String? licensePhoto;
  String? experienceCertificate;

  Future<void> pickDocument(ValueChanged<String> onPicked) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 35,
      maxWidth: 700,
    );
    if (picked == null) return;

    var bytes = await picked.readAsBytes();
    final compressed = FormatUtils.compressImageBytes(bytes, maxDimension: 700, quality: 35);
    if (compressed != null) bytes = compressed;
    if (bytes.length > 300 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الصورة كبيرة جداً، اختر صورة أصغر من 300KB')),
        );
      }
      return;
    }

    onPicked('data:image/jpeg;base64,${base64Encode(bytes)}');
  }

  Future<void> pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(1990),
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          dialogBackgroundColor: Colors.white,
          colorScheme: Theme.of(context).colorScheme.copyWith(surface: Colors.white),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      birthDate.text =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> submit() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => loading = true);
    try {
      await ApiClient.submitDoctorRequest(
        name: fullName.text.trim(),
        specialty: specialty.text.trim(),
        nationalId: nationalId.text.trim(),
        birthDate: birthDate.text.trim(),
        gender: gender,
        university: university.text.trim(),
        graduationYear: graduationYear.text.trim(),
        licenseNo: licenseNo.text.trim(),
        experienceYears: experienceYears.text.trim(),
        currentWork: currentWork.text.trim(),
        personalPhoto: personalPhoto,
        nationalIdPhoto: nationalIdPhoto,
        graduationCertificate: graduationCertificate,
        licensePhoto: licensePhoto,
        experienceCertificate: experienceCertificate,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال الطلب بنجاح')));
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const DoctorWaitingScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('حدث خطأ في الحفظ: $e')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.grey.shade100,
        appBar: AppBar(backgroundColor: Colors.white, elevation: 0, centerTitle: true, iconTheme: const IconThemeData(color: Colors.black), title: const Text('بيانات طلب الانضمام', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
        body: CenteredContent(
          maxWidth: 700,
          child: Form(
          key: formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              sectionCard(title: 'البيانات الشخصية', children: [
                customField('الاسم الرباعي', fullName),
                customField('رقم الهوية / جواز السفر', nationalId),
                customField('تاريخ الميلاد', birthDate, readOnly: true, onTap: pickBirthDate),
                genderSection(),
              ]),
              const SizedBox(height: 18),
              sectionCard(title: 'البيانات المهنية', children: [
                customField('التخصص الطبي', specialty),
                customField('اسم الجامعة', university),
                customField('سنة التخرج', graduationYear, keyboardType: TextInputType.number),
                customField('رقم الترخيص الطبي', licenseNo,keyboardType: TextInputType.number),
                customField('عدد سنوات الخبرة', experienceYears, keyboardType: TextInputType.number),
                customField('جهة العمل الحالية / المستشفى', currentWork),
              ]),
              const SizedBox(height: 18),
              sectionCard(title: 'المستندات المطلوبة', children: [
                documentTile('الصورة الشخصية', personalPhoto, (v) => setState(() => personalPhoto = v)),
                documentTile('صورة الهوية / جواز السفر', nationalIdPhoto, (v) => setState(() => nationalIdPhoto = v)),
                documentTile('شهادة التخرج', graduationCertificate, (v) => setState(() => graduationCertificate = v)),
                documentTile('ترخيص مزاولة المهنة', licensePhoto, (v) => setState(() => licensePhoto = v)),
                documentTile('شهادات الخبرة', experienceCertificate, (v) => setState(() => experienceCertificate = v), required: false),
              ]),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: loading ? null : submit,
                  child: loading ? const CircularProgressIndicator(color: Colors.white) : const Text('إرسال الطلب', style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ]),
          ),
        ),
        ),
      ),
    );
  }

  Widget sectionCard({required String title, required List<Widget> children}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10)]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), const SizedBox(height: 18), ...children]),
      );

  Widget customField(String hint, TextEditingController controller, {TextInputType? keyboardType, bool readOnly = false, VoidCallback? onTap}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          readOnly: readOnly,
          onTap: onTap,
          validator: (v) => (v == null || v.trim().isEmpty) ? 'هذا الحقل مطلوب' : null,
          decoration: InputDecoration(hintText: hint, filled: true, fillColor: Colors.grey.shade50, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade300)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade300)), focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.blue))),
        ),
      );

  Widget documentTile(String label, String? value, ValueChanged<String> onPicked, {bool required = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          if (value != null)
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(width: 44, height: 44, child: AppImageHelper.image(value, fit: BoxFit.cover)),
              ),
            ),
          Expanded(
            child: Text(
              value == null ? '$label${required ? '' : ' (اختياري)'}' : label,
              style: TextStyle(color: value == null ? Colors.grey.shade700 : Colors.black87),
            ),
          ),
          TextButton.icon(
            onPressed: () => pickDocument(onPicked),
            icon: const Icon(Icons.upload_file, size: 18),
            label: Text(value == null ? 'رفع' : 'تغيير'),
          ),
        ],
      ),
    );
  }

  Widget genderSection() => Row(children: [Expanded(child: genderButton('ذكر')), const SizedBox(width: 10), Expanded(child: genderButton('أنثى'))]);

  Widget genderButton(String title) {
    final selected = gender == title;
    return GestureDetector(
      onTap: () => setState(() => gender = title),
      child: Container(height: 50, decoration: BoxDecoration(color: selected ? Colors.blue.shade50 : Colors.grey.shade100, borderRadius: BorderRadius.circular(14), border: Border.all(color: selected ? Colors.blue : Colors.transparent)), child: Center(child: Text(title, style: TextStyle(color: selected ? Colors.blue : Colors.black, fontWeight: FontWeight.bold)))),
    );
  }
}
