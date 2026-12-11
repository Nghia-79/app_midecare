// Chức năng: Màn hình danh mục thuốc chia 2 tab (Đang dùng / Đã ngưng), hiển thị badge tồn kho, khung giờ uống và Hero icon

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/app_router.dart';
import '../../core/utils/quantity_formatter.dart';
import '../../models/medicine_model.dart';
import '../../providers/medicine_provider.dart';
import '../../widgets/medicine_icon_helper.dart';

class MedicineListScreen extends StatefulWidget {
  const MedicineListScreen({super.key});

  @override
  State<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends State<MedicineListScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<MedicineModel> _filter(List<MedicineModel> source) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return source;
    return source
        .where(
          (m) =>
              m.tenThuoc.toLowerCase().contains(q) ||
              (m.hamLuong?.toLowerCase().contains(q) ?? false),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MedicineProvider>();
    final activeList = _filter(provider.activeMedicines);
    final inactiveList = _filter(provider.inactiveMedicines);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Danh mục thuốc'),
          actions: [
            IconButton(
              tooltip: 'Cài đặt',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => context.push(AppRoutes.settings),
            ),
          ],
          bottom: TabBar(
            labelColor: AppColors.primaryDark,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'Đang dùng (${provider.activeMedicines.length})'),
              Tab(text: 'Đã ngưng (${provider.inactiveMedicines.length})'),
            ],
          ),
        ),
        body: Column(
          children: [
            // Thanh tìm kiếm nhanh theo tên hoặc hàm lượng thuốc
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Tìm theo tên thuốc hoặc hàm lượng...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),

            // Thông báo lỗi nếu tải dữ liệu thất bại
            if (provider.errorMessage != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text(
                  provider.errorMessage!,
                  style: const TextStyle(
                    color: AppColors.statusMissed,
                    fontSize: 13,
                  ),
                ),
              ),

            Expanded(
              child: TabBarView(
                children: [
                  _buildMedicineList(
                    context,
                    items: activeList,
                    provider: provider,
                    emptyTitle: 'Chưa có thuốc đang sử dụng',
                    emptySubtitle:
                        'Bấm nút "+ Thêm thuốc" bên dưới để thêm loại thuốc đầu tiên và lập khung giờ nhắc uống.',
                  ),
                  _buildMedicineList(
                    context,
                    items: inactiveList,
                    provider: provider,
                    emptyTitle: 'Không có thuốc đã ngưng',
                    emptySubtitle:
                        'Những thuốc bạn chọn "Ngưng sử dụng" sẽ nằm tại đây và vẫn giữ nguyên lịch sử uống.',
                  ),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'fab_add_medicine',
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          onPressed: () => context.push(AppRoutes.medicineNew),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Thêm thuốc'),
        ),
      ),
    );
  }

  Widget _buildMedicineList(
    BuildContext context, {
    required List<MedicineModel> items,
    required MedicineProvider provider,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    if (provider.isLoading && provider.medicines.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => provider.loadMedicines(),
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(32),
              children: [
                const SizedBox(height: 48),
                const Icon(
                  Icons.medication_outlined,
                  size: 64,
                  color: AppColors.textHint,
                ),
                const SizedBox(height: 16),
                Text(
                  emptyTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  emptySubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final medicine = items[index];
                return _MedicineCard(
                  medicine: medicine,
                  provider: provider,
                );
              },
            ),
    );
  }
}

// Thẻ hiển thị từng loại thuốc trong danh sách
class _MedicineCard extends StatelessWidget {
  final MedicineModel medicine;
  final MedicineProvider provider;

  const _MedicineCard({
    required this.medicine,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final color = AppColors.fromHex(medicine.mauSac);
    final schedules = provider.schedulesOf(medicine.id);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.medicineDetail(medicine.id)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Hero animation liên kết mượt sang màn hình Chi tiết thuốc (Mục 5.3)
                  Hero(
                    tag: 'medicine_icon_${medicine.id}',
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        MedicineIconHelper.getIcon(medicine.bieuTuong),
                        color: color,
                        size: 26,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          medicine.tenThuoc,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (medicine.hamLuong != null ||
                            medicine.huongDan != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            [
                              if (medicine.hamLuong != null) medicine.hamLuong!,
                              if (medicine.huongDan != null) medicine.huongDan!,
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        StockBadge(medicine: medicine),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textHint,
                  ),
                ],
              ),

              // Danh sách các khung giờ uống trong ngày (chỉ hiện khi thuốc đang dùng)
              if (medicine.dangHoatDong && schedules.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: schedules.map((s) {
                    final dose = formatQuantityWithUnit(
                      s.lieuLuong,
                      medicine.heSoQuyDoi,
                      medicine.donViTinh,
                    );
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.alarm_rounded, size: 14, color: color),
                          const SizedBox(width: 4),
                          Text(
                            '${s.gioUong} • $dose',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
