import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/ai_service.dart';
import 'package:crytoapp/models/user_model.dart';
import 'package:crytoapp/pages/Login.dart';
import 'package:crytoapp/providers/graph_provider.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/providers/theme_provider.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  UserModel? _userProfile;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!mounted) return;
      if (doc.data() != null) {
        setState(() => _userProfile = UserModel.fromMap(doc.data()));
      }
    } catch (_) {}
  }

  Future<void> _clearCache() async {
    final market = context.read<MarketProvider>();
    final graph = context.read<GraphProvider>();
    await market.clearCache();
    graph.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã xoá bộ nhớ đệm. Đang tải lại dữ liệu USD...')),
    );
    await market.fetchData(force: true);
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final user = FirebaseAuth.instance.currentUser;
    final String displayName = _userProfile != null
        ? '${_userProfile!.firstName ?? ""} ${_userProfile!.secondName ?? ""}'.trim()
        : '';

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.l),
        children: [
          const SectionHeader(title: 'Giao diện & Tiền tệ'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    theme.isDark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    color: AppColors.accent,
                  ),
                  title: const Text('Chế độ tối (Dark Mode)'),
                  subtitle: Text(
                    theme.isDark ? 'Đang bật giao diện tối' : 'Đang bật giao diện sáng',
                    style: AppText.caption(context, size: 12),
                  ),
                  value: theme.isDark,
                  onChanged: (_) => theme.toggleTheme(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.attach_money_rounded,
                      color: AppColors.accent),
                  title: const Text('Đơn vị tiền tệ'),
                  subtitle: Text(
                    'Đô la Mỹ (USD) — trực tiếp từ CoinGecko',
                    style: AppText.caption(context, size: 12),
                  ),
                  trailing: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: context.palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('USD', style: AppText.number(context, size: 12)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          const SectionHeader(title: 'Dữ liệu & Bộ nhớ đệm'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.refresh_rounded,
                      color: AppColors.accent),
                  title: const Text('Làm mới dữ liệu thị trường'),
                  subtitle: Text(
                    'Đồng bộ giá và biểu đồ USD mới nhất',
                    style: AppText.caption(context, size: 12),
                  ),
                  onTap: () async {
                    await context.read<MarketProvider>().fetchData(force: true);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Đã cập nhật dữ liệu thị trường.')),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined,
                      color: AppColors.accent),
                  title: const Text('Xoá bộ nhớ đệm'),
                  subtitle: Text(
                    'Xoá dữ liệu thị trường & biểu đồ đã lưu tạm',
                    style: AppText.caption(context, size: 12),
                  ),
                  onTap: _clearCache,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          const SectionHeader(title: 'Tài khoản'),
          AppCard(
            padding: EdgeInsets.zero,
            child: user == null
                ? ListTile(
                    leading: const Icon(Icons.login_rounded,
                        color: AppColors.accent),
                    title: const Text('Đăng nhập tài khoản'),
                    subtitle: Text(
                      'Hiện đang dùng ở chế độ khách',
                      style: AppText.caption(context, size: 12),
                    ),
                    onTap: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ),
                  )
                : Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_outline_rounded,
                            color: AppColors.accent),
                        title: Text(displayName.isEmpty
                            ? (user.email ?? 'Tài khoản')
                            : displayName),
                        subtitle: Text(
                          user.email ?? user.uid,
                          style: AppText.caption(context, size: 12),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.logout_rounded,
                            color: AppColors.danger),
                        title: const Text(
                          'Đăng xuất',
                          style: TextStyle(
                              color: AppColors.danger,
                              fontWeight: FontWeight.w600),
                        ),
                        onTap: _logout,
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.xl),

          const SectionHeader(title: 'Thông tin ứng dụng'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  title: const Text('Phiên bản'),
                  trailing: Text('1.0.0', style: AppText.caption(context, size: 13)),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Nguồn dữ liệu giá & biểu đồ'),
                  subtitle: Text(
                    'Crypto.com Exchange API v1 (Live USD) + CoinGecko API v3',
                    style: AppText.caption(context, size: 12),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Nguồn tin tức'),
                  subtitle: Text('Cointelegraph RSS',
                      style: AppText.caption(context, size: 12)),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Trợ lý AI'),
                  subtitle: Text(
                    AIService.hasKey
                        ? 'Đã kích hoạt Gemini AI + phân tích định lượng cục bộ'
                        : 'Đang dùng phân tích định lượng cục bộ (chưa cấu hình GEMINI_API_KEY)',
                    style: AppText.caption(context, size: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
