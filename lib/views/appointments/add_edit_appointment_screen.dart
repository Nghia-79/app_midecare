// Chức năng: Biểu mẫu Thêm / Sửa lịch hẹn tái khám (chọn ngày giờ, số giờ nhắc trước và ghi chú dặn dò)

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/pocketbase_service.dart';
import '../../core/utils/date_time_utils.dart';
import '../../models/appointment_model.dart';
import '../../providers/appointment_provider.dart';

class AddEditAppointmentScreen extends StatefulWidget {
  final String? appointmentId;

  const AddEditAppointmentScreen({super.key, this.appointmentId});

  @override
  State<AddEditAppointmentScreen> createState() =>
      _AddEditAppointmentScreenState();
}

class _AddEditAppointmentScreenState extends State<AddEditAppointmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _doctorCtrl = TextEditingController();
  final _reminderCtrl = TextEditingController(text: '24');
  final _noteCtrl = TextEditingController();

  late String _dateStr;
  String _timeStr = '08:00';
  AppointmentModel? _editing;
  bool _isSaving = false;

  bool get _isEditMode => widget.appointmentId != null;

  static const List<int> _reminderSuggestions = [1, 2, 12, 24, 48];

  @override
  void initState() {
    super.initState();
    // Mặc định gợi ý ngày khám là 7 ngày sau hôm nay
    _dateStr = DateTimeUtils.formatDate(
      DateTime.now().add(const Duration(days: 7)),
    );

    if (_isEditMode) {
      final existing = context
          .read<AppointmentProvider>()
          .findById(widget.appointmentId!);
      if (existing != null) {
        _editing = existing;
        _titleCtrl.text = existing.tieuDe;
        _doctorCtrl.text = existing.bacSiBenhVien ?? '';
        _reminderCtrl.text = '${existing.nhacTruocGio}';
        _noteCtrl.text = existing.ghiChu ?? '';

        final parts = existing.thoiGianHen.split(' ');
        if (parts.length >= 2) {
          _dateStr = parts[0];
          _timeStr = parts[1];
        }
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _doctorCtrl.dispose();
    _reminderCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final init = DateTimeUtils.parseDate(_dateStr) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() => _dateStr = DateTimeUtils.formatDate(picked));
  }

  Future<void> _pickTime() async {
    final parts = _timeStr.split(':');
    final init = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: int.tryParse(parts[1]) ?? 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: init,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() => _timeStr = '$hh:$mm');
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final reminderHours = int.tryParse(_reminderCtrl.text.trim());
    if (reminderHours == null || reminderHours < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Số giờ nhắc trước phải là số không âm.')),
      );
      return;
    }

    final userId = PocketBaseService.instance.currentUserId ?? '';
    final model = AppointmentModel(
      id: _editing?.id ?? '',
      userId: userId,
      tieuDe: _titleCtrl.text.trim(),
      bacSiBenhVien:
          _doctorCtrl.text.trim().isEmpty ? null : _doctorCtrl.text.trim(),
      thoiGianHen: DateTimeUtils.combineDateAndTime(_dateStr, _timeStr),
      nhacTruocGio: reminderHours,
      daHoanThanh: _editing?.daHoanThanh ?? false,
      ghiChu: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
    );

    setState(() => _isSaving = true);
    final provider = context.read<AppointmentProvider>();
    final ok = _isEditMode
        ? await provider.updateAppointment(model)
        : await provider.addAppointment(model);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditMode
                ? 'Đã cập nhật lịch hẹn tái khám'
                : 'Đã thêm lịch hẹn và đặt thông báo nhắc',
          ),
        ),
      );
      context.pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.statusMissed,
          content: Text(provider.errorMessage ?? 'Không thể lưu lịch hẹn.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditMode ? 'Sửa lịch hẹn tái khám' : 'Thêm lịch hẹn tái khám',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            TextFormField(
              controller: _titleCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Tiêu đề lịch khám *',
                hintText: 'Ví dụ: Khám tim mạch, Tái khám nội tổng quát...',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Vui lòng nhập tiêu đề lịch khám'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _doctorCtrl,
              decoration: const InputDecoration(
                labelText: 'Bác sĩ / Bệnh viện (tùy chọn)',
                hintText: 'Ví dụ: BS. Nguyễn Văn A - BV Đa khoa Cần Thơ',
                prefixIcon: Icon(Icons.local_hospital_outlined),
              ),
            ),
            const SizedBox(height: 14),

            // Chọn ngày và giờ khám
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Ngày hẹn',
                        prefixIcon:
                            Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(DateTimeUtils.formatDisplayDate(_dateStr)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickTime,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Giờ hẹn',
                        prefixIcon: Icon(Icons.access_time_rounded, size: 18),
                      ),
                      child: Text(_timeStr),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Số giờ nhắc trước
            TextFormField(
              controller: _reminderCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nhắc trước bao nhiêu giờ *',
                suffixText: 'giờ',
              ),
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n < 0) return 'Nhập số nguyên >= 0';
                return null;
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _reminderSuggestions.map((h) {
                return ActionChip(
                  label: Text('Trước $h giờ'),
                  onPressed: () => setState(() => _reminderCtrl.text = '$h'),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _noteCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Ghi chú dặn dò (tùy chọn)',
                hintText: 'Ví dụ: Nhịn ăn sáng để xét nghiệm máu, mang sổ khám cũ...',
              ),
            ),
            const SizedBox(height: 28),

            ElevatedButton(
              onPressed: _isSaving ? null : _handleSave,
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(_isEditMode ? 'Lưu thay đổi' : 'Lưu lịch hẹn'),
            ),
          ],
        ),
      ),
    );
  }
}
