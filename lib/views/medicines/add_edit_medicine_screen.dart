// Chức năng: Biểu mẫu Thêm / Sửa thuốc và các khung giờ uống (khóa chỉ đọc tồn kho khi ở chế độ Sửa theo Mục 4.6)

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/pb_schema.dart';
import '../../core/network/pocketbase_service.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/utils/quantity_formatter.dart';
import '../../models/medicine_model.dart';
import '../../providers/medicine_provider.dart';
import '../../widgets/medicine_icon_helper.dart';

// 1 dòng nhập khung giờ + liều uống trong form
class _ScheduleRowItem {
  String gioUong;
  final TextEditingController doseCtrl;

  _ScheduleRowItem({required this.gioUong, required String initialDose})
      : doseCtrl = TextEditingController(text: initialDose);

  void dispose() => doseCtrl.dispose();
}

class AddEditMedicineScreen extends StatefulWidget {
  // Nếu medicineId == null -> Thêm mới; khác null -> Sửa thuốc hiện có
  final String? medicineId;

  const AddEditMedicineScreen({super.key, this.medicineId});

  @override
  State<AddEditMedicineScreen> createState() => _AddEditMedicineScreenState();
}

class _AddEditMedicineScreenState extends State<AddEditMedicineScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _strengthCtrl = TextEditingController();
  final _unitCtrl = TextEditingController(text: 'viên');
  final _stockCtrl = TextEditingController(text: '10');
  final _thresholdCtrl = TextEditingController(text: '4');
  final _instructionsCtrl = TextEditingController();

  late String _startDate;
  String? _endDate;
  String _selectedColorHex = AppColors.medicineHexPalette.first;
  String _selectedIconKey = 'pill';
  String _dangBaoChe = DangBaoCheValues.vienDem;
  int _heSoQuyDoi = AppConstants.scaleCountable;

  final List<_ScheduleRowItem> _scheduleRows = [];
  MedicineModel? _editingMedicine;
  bool _isSaving = false;

  bool get _isEditMode => widget.medicineId != null;

  static const List<String> _unitSuggestions = ['viên', 'nang', 'gói'];
  static const List<String> _instructionSuggestions = [
    'Uống sau ăn',
    'Uống trước ăn 30 phút',
    'Uống nhiều nước',
    'Uống trước khi ngủ',
  ];

  @override
  void initState() {
    super.initState();
    _startDate = DateTimeUtils.formatDate(DateTime.now());

    if (_isEditMode) {
      final provider = context.read<MedicineProvider>();
      final existing = provider.findById(widget.medicineId!);
      if (existing != null) {
        _editingMedicine = existing;
        _nameCtrl.text = existing.tenThuoc;
        _strengthCtrl.text = existing.hamLuong ?? '';
        _unitCtrl.text = existing.donViTinh;
        _dangBaoChe = existing.dangBaoChe;
        _heSoQuyDoi = existing.heSoQuyDoi;
        _stockCtrl.text = formatScaledQuantity(
          existing.soLuongTon,
          existing.heSoQuyDoi,
        );
        _thresholdCtrl.text = formatScaledQuantity(
          existing.nguongCanhBaoTon,
          existing.heSoQuyDoi,
        );
        _instructionsCtrl.text = existing.huongDan ?? '';
        _startDate = existing.ngayBatDau;
        _endDate = existing.ngayKetThuc;
        _selectedColorHex =
            existing.mauSac ?? AppColors.medicineHexPalette.first;
        _selectedIconKey = existing.bieuTuong ?? 'pill';

        final existingSchedules = provider.schedulesOf(existing.id);
        for (final s in existingSchedules) {
          _scheduleRows.add(
            _ScheduleRowItem(
              gioUong: s.gioUong,
              initialDose: formatScaledQuantity(
                s.lieuLuong,
                existing.heSoQuyDoi,
              ),
            ),
          );
        }
      }
    }

    // Mặc định luôn có sẵn 1 khung giờ buổi sáng (08:00, liều 1)
    if (_scheduleRows.isEmpty) {
      _scheduleRows.add(_ScheduleRowItem(gioUong: '08:00', initialDose: '1'));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _strengthCtrl.dispose();
    _unitCtrl.dispose();
    _stockCtrl.dispose();
    _thresholdCtrl.dispose();
    _instructionsCtrl.dispose();
    for (final row in _scheduleRows) {
      row.dispose();
    }
    super.dispose();
  }

  // Mở bộ chọn ngày (Ngày bắt đầu / Ngày kết thúc)
  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart
        ? (DateTimeUtils.parseDate(_startDate) ?? DateTime.now())
        : (DateTimeUtils.parseDate(_endDate) ??
            DateTimeUtils.parseDate(_startDate) ??
            DateTime.now());

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;

    setState(() {
      final ymd = DateTimeUtils.formatDate(picked);
      if (isStart) {
        _startDate = ymd;
        if (_endDate != null && _endDate!.compareTo(_startDate) < 0) {
          _endDate = null;
        }
      } else {
        _endDate = ymd;
      }
    });
  }

  // Mở bộ chọn giờ 24h cho từng khung giờ uống
  Future<void> _pickScheduleTime(int index) async {
    final parts = _scheduleRows[index].gioUong.split(':');
    final initTime = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: int.tryParse(parts[1]) ?? 0,
    );

    final picked = await showTimePicker(
      context: context,
      initialTime: initTime,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;

    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() {
      _scheduleRows[index].gioUong = '$hh:$mm';
    });
  }

  // Thêm 1 dòng khung giờ uống mới (tự gợi ý giờ tiếp theo 12:00 / 20:00)
  void _addScheduleRow() {
    final existing = _scheduleRows.map((r) => r.gioUong).toSet();
    String nextTime = '20:00';
    for (final candidate in ['08:00', '12:00', '18:00', '20:00', '21:00']) {
      if (!existing.contains(candidate)) {
        nextTime = candidate;
        break;
      }
    }
    setState(() {
      _scheduleRows.add(_ScheduleRowItem(gioUong: nextTime, initialDose: '1'));
    });
  }

  // Kiểm tra dữ liệu và lưu lên PocketBase qua MedicineProvider
  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    // Kiểm tra ngày kết thúc >= ngày bắt đầu
    if (_endDate != null && _endDate!.compareTo(_startDate) < 0) {
      _showSnack('Ngày kết thúc phải sau hoặc bằng ngày bắt đầu.');
      return;
    }

    // Kiểm tra đơn vị tính hợp lệ
    final unit = _unitCtrl.text.trim();
    if (unit.isEmpty) {
      _showSnack('Vui lòng nhập đơn vị tính.');
      return;
    }

    // Kiểm tra tồn kho & ngưỡng cảnh báo
    final stockScaled = _isEditMode
        ? (_editingMedicine?.soLuongTon ?? 0)
        : parseToScaledQuantity(_stockCtrl.text, _heSoQuyDoi);
    if (stockScaled == null || stockScaled < 0) {
      _showSnack('Số lượng tồn kho phải là số nguyên không âm.');
      return;
    }

    final thresholdScaled = parseToScaledQuantity(
      _thresholdCtrl.text,
      _heSoQuyDoi,
    );
    if (thresholdScaled == null || thresholdScaled < 0) {
      _showSnack('Ngưỡng cảnh báo phải là số nguyên không âm.');
      return;
    }

    // Kiểm tra danh sách khung giờ & liều uống > 0 & không trùng giờ
    final drafts = <ScheduleDraft>[];
    final seenTimes = <String>{};
    for (final row in _scheduleRows) {
      final doseScaled = parseToScaledQuantity(row.doseCtrl.text, _heSoQuyDoi);
      if (doseScaled == null || doseScaled <= 0) {
        _showSnack('Liều uống ở cữ ${row.gioUong} phải lớn hơn 0.');
        return;
      }
      if (!seenTimes.add(row.gioUong)) {
        _showSnack('Khung giờ ${row.gioUong} bị trùng. Hãy chọn giờ khác.');
        return;
      }
      drafts.add(ScheduleDraft(gioUong: row.gioUong, lieuLuong: doseScaled));
    }

    final userId = PocketBaseService.instance.currentUserId ?? '';
    final medicine = MedicineModel(
      id: _editingMedicine?.id ?? '',
      userId: userId,
      tenThuoc: _nameCtrl.text.trim(),
      hamLuong:
          _strengthCtrl.text.trim().isEmpty ? null : _strengthCtrl.text.trim(),
      dangBaoChe: _dangBaoChe,
      donViTinh: unit,
      heSoQuyDoi: _heSoQuyDoi,
      soLuongTon: stockScaled,
      nguongCanhBaoTon: thresholdScaled,
      ngayBatDau: _startDate,
      ngayKetThuc: _endDate,
      huongDan: _instructionsCtrl.text.trim().isEmpty
          ? null
          : _instructionsCtrl.text.trim(),
      mauSac: _selectedColorHex,
      bieuTuong: _selectedIconKey,
      dangHoatDong: _editingMedicine?.dangHoatDong ?? true,
    );

    setState(() => _isSaving = true);
    final provider = context.read<MedicineProvider>();

    bool success;
    if (_isEditMode) {
      success = await provider.updateMedicineWithSchedules(
        medicine: medicine,
        schedules: drafts,
      );
    } else {
      final created = await provider.addMedicineWithSchedules(
        medicine: medicine,
        schedules: drafts,
      );
      success = created != null;
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      _showSnack(
        _isEditMode ? 'Đã cập nhật thông tin thuốc' : 'Đã thêm thuốc mới thành công',
      );
      context.pop();
    } else {
      _showSnack(provider.errorMessage ?? 'Không thể lưu thuốc, vui lòng thử lại.');
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = AppColors.fromHex(_selectedColorHex);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Sửa thông tin thuốc' : 'Thêm thuốc mới'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            // --- 1. Thông tin cơ bản ---
            const _SectionLabel('Thông tin thuốc'),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Tên thuốc *',
                hintText: 'Ví dụ: Paracetamol, Amlodipine...',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên thuốc' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _strengthCtrl,
              decoration: const InputDecoration(
                labelText: 'Hàm lượng / Nồng độ (tùy chọn)',
                hintText: 'Ví dụ: 500 mg, 5 mg...',
              ),
            ),
            const SizedBox(height: 12),

            // Đơn vị tính + gợi ý chip nhanh
            TextFormField(
              controller: _unitCtrl,
              decoration: const InputDecoration(
                labelText: 'Đơn vị tính *',
                hintText: 'viên, nang, gói...',
              ),
              validator: (v) {
                final clean = v?.trim() ?? '';
                if (clean.isEmpty) return 'Vui lòng nhập đơn vị tính';
                if (RegExp(r'^\d+$').hasMatch(clean)) {
                  return 'Đơn vị không được chỉ gồm chữ số';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _unitSuggestions.map((u) {
                return ActionChip(
                  label: Text(u),
                  onPressed: () => setState(() => _unitCtrl.text = u),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // --- 2. Tồn kho & Ngưỡng cảnh báo ---
            const _SectionLabel('Tồn kho & Cảnh báo'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _stockCtrl,
                    // Mục 4.6 & Checklist 7.2: Màn hình Sửa khóa chỉ đọc tồn kho!
                    readOnly: _isEditMode,
                    enabled: !_isEditMode,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Tồn kho hiện có *',
                      helperText: _isEditMode
                          ? 'Chỉ tăng qua "Nạp thêm kho"'
                          : null,
                      fillColor: _isEditMode
                          ? AppColors.border.withValues(alpha: 0.45)
                          : AppColors.surface,
                    ),
                    validator: (v) {
                      if (_isEditMode) return null;
                      final parsed =
                          parseToScaledQuantity(v ?? '', _heSoQuyDoi);
                      if (parsed == null || parsed < 0) {
                        return 'Số nguyên >= 0';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _thresholdCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Ngưỡng sắp hết *',
                      helperText: 'Báo cam khi <= mức này',
                    ),
                    validator: (v) {
                      final parsed =
                          parseToScaledQuantity(v ?? '', _heSoQuyDoi);
                      if (parsed == null || parsed < 0) {
                        return 'Số nguyên >= 0';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // --- 3. Khung giờ uống trong ngày ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const _SectionLabel('Khung giờ uống trong ngày'),
                TextButton.icon(
                  onPressed: _addScheduleRow,
                  icon: const Icon(Icons.add_alarm_rounded, size: 18),
                  label: const Text('Thêm giờ'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...List.generate(_scheduleRows.length, (i) {
              final row = _scheduleRows[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        // Chọn giờ uống
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _pickScheduleTime(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: activeColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.access_time_rounded,
                                  size: 18,
                                  color: activeColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  row.gioUong,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: activeColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Ô nhập liều uống của cữ này
                        Expanded(
                          child: TextFormField(
                            controller: row.doseCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Liều (${_unitCtrl.text.trim().isEmpty ? 'viên' : _unitCtrl.text.trim()})',
                              isDense: true,
                            ),
                            validator: (v) {
                              final parsed = parseToScaledQuantity(
                                v ?? '',
                                _heSoQuyDoi,
                              );
                              if (parsed == null || parsed <= 0) {
                                return 'Phải > 0';
                              }
                              return null;
                            },
                          ),
                        ),
                        if (_scheduleRows.length > 1)
                          IconButton(
                            tooltip: 'Xóa khung giờ này',
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.statusMissed,
                            ),
                            onPressed: () {
                              setState(() {
                                final removed = _scheduleRows.removeAt(i);
                                removed.dispose();
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 14),

            // --- 4. Thời gian đợt điều trị & Hướng dẫn ---
            const _SectionLabel('Đợt sử dụng & Hướng dẫn'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _pickDate(isStart: true),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Ngày bắt đầu',
                        prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(DateTimeUtils.formatDisplayDate(_startDate)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _pickDate(isStart: false),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Ngày kết thúc',
                        suffixIcon: _endDate != null
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => setState(() => _endDate = null),
                              )
                            : null,
                      ),
                      child: Text(
                        _endDate != null
                            ? DateTimeUtils.formatDisplayDate(_endDate!)
                            : 'Uống lâu dài',
                        style: TextStyle(
                          color: _endDate != null
                              ? AppColors.textPrimary
                              : AppColors.textHint,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _instructionsCtrl,
              decoration: const InputDecoration(
                labelText: 'Hướng dẫn sử dụng (tùy chọn)',
                hintText: 'Uống sau ăn, uống nhiều nước...',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _instructionSuggestions.map((text) {
                return ActionChip(
                  label: Text(text, style: const TextStyle(fontSize: 12)),
                  onPressed: () => setState(() => _instructionsCtrl.text = text),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // --- 5. Màu & Biểu tượng nhận diện ---
            const _SectionLabel('Màu sắc & Biểu tượng nhận diện'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: AppColors.medicineHexPalette.map((hex) {
                final c = AppColors.fromHex(hex);
                final selected = _selectedColorHex == hex;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColorHex = hex),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(color: AppColors.textPrimary, width: 2.5)
                          : null,
                    ),
                    child: selected
                        ? const Icon(Icons.check, color: Colors.white, size: 20)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: MedicineIconHelper.icons.entries.map((entry) {
                final selected = _selectedIconKey == entry.key;
                return ChoiceChip(
                  selected: selected,
                  selectedColor: activeColor.withValues(alpha: 0.18),
                  avatar: Icon(
                    entry.value.$1,
                    size: 18,
                    color: selected ? activeColor : AppColors.textSecondary,
                  ),
                  label: Text(entry.value.$2),
                  onSelected: (_) => setState(() => _selectedIconKey = entry.key),
                );
              }).toList(),
            ),
            const SizedBox(height: 28),

            // Nút Lưu thuốc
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
                  : Text(_isEditMode ? 'Lưu thay đổi' : 'Lưu thuốc & Lịch uống'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
  }
}
