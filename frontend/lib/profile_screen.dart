import 'package:flutter/material.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'main.dart';
import 'responsive.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  TextEditingController name = TextEditingController();
  TextEditingController phone = TextEditingController();
  TextEditingController email = TextEditingController();
  TextEditingController date = TextEditingController();

  String gender = 'MALE';
  bool isEditing = false;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    loadUser();
  }

  Future<void> loadUser() async {
    try {
      final user = await ApiClient.getCurrentUser();
      name.text = user['name']?.toString() ?? '';
      phone.text = user['phone']?.toString() ?? '';
      email.text = user['email']?.toString() ?? '';
      final birthDate = user['birthDate']?.toString();
      date.text = birthDate == null ? '' : birthDate.split('T').first;
      gender = user['gender']?.toString() ?? 'MALE';
    } catch (e) {
      error = 'تعذر تحميل البيانات: $e';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> pickBirthDate() async {
    final initial = DateTime.tryParse(date.text) ?? DateTime(1990);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        date.text =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> save() async {
    try {
      await ApiClient.updateCurrentUser({
        'name': name.text.trim(),
        if (phone.text.trim().isNotEmpty) 'phone': phone.text.trim(),
        if (date.text.trim().isNotEmpty) 'birthDate': date.text.trim(),
        'gender': gender,
      });
      if (!mounted) return;
      setState(() => isEditing = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ البيانات')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ البيانات: $e')));
    }
  }

  Future<void> logout() async {
    await AuthService.signOut();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    email.dispose();
    date.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xffF4F6F9),
        appBar: AppBar(
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white,
          centerTitle: true,
          title: const Text('حسابي'),
          actions: [
            TextButton(
              onPressed: loading
                  ? null
                  : () {
                      if (isEditing) {
                        save();
                      } else {
                        setState(() => isEditing = true);
                      }
                    },
              child: Text(
                isEditing ? 'حفظ' : 'تعديل',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            )
          ],
        ),
        body: CenteredContent(
          child: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? Center(child: Text(error!, style: const TextStyle(color: Colors.red)))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  profileHeader(),
                  const SizedBox(height: 16),
                  sectionCard(
                    title: 'البيانات الشخصية',
                    children: [
                      buildField('الاسم', name, Icons.person, readOnly: !isEditing),
                      buildField('الهاتف', phone, Icons.phone, readOnly: !isEditing),
                      buildField('الإيميل', email, Icons.email, readOnly: true),
                      buildField(
                        'تاريخ الميلاد',
                        date,
                        Icons.calendar_today,
                        readOnly: !isEditing,
                        onTap: isEditing ? pickBirthDate : null,
                      ),
                      genderSelector(),
                    ],
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('تسجيل الخروج', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
        ),
      ),
    );
  }

  Widget profileHeader() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: Colors.blue.shade50,
            child: const Icon(Icons.person, color: Colors.blue, size: 42),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.text.isEmpty ? 'مستخدم' : name.text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
            ]),
          ),
        ],
      ),
    );
  }

  Widget sectionCard({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        const SizedBox(height: 14),
        ...children,
      ]),
    );
  }

  Widget buildField(String label, TextEditingController controller, IconData icon, {bool readOnly = true, VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        readOnly: readOnly,
        onTap: onTap,
        textAlign: TextAlign.right,
        decoration: InputDecoration(
          // labelText: label,
          prefixIcon: Icon(icon, color: Colors.blue),
          filled: true,
          fillColor: readOnly ? Colors.grey.shade100 : Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        ),
      ),
    );
  }

  Widget genderSelector() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('الجنس', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(child: genderChip('MALE', 'ذكر')),
          const SizedBox(width: 10),
          Expanded(child: genderChip('FEMALE', 'أنثى')),
        ],
      ),
    ]);
  }

  Widget genderChip(String value, String label) {
    final selected = gender == value;
    return GestureDetector(
      onTap: isEditing ? () => setState(() => gender = value) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? Colors.blue.shade50 : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? Colors.blue : Colors.transparent),
        ),
        child: Center(
          child: Text(label, style: TextStyle(color: selected ? Colors.blue : Colors.black87, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}
