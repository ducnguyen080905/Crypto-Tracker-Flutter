import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/pages/Favorites.dart';
import 'package:crytoapp/pages/Market.dart';
import 'package:crytoapp/pages/Protfolio.dart';
import 'package:crytoapp/pages/SearchPage.dart';
import 'package:crytoapp/pages/SettingsPage.dart';
import 'package:crytoapp/pages/ai_assistant_page.dart';
import 'package:crytoapp/pages/news.dart';
import 'package:crytoapp/providers/portfolio_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  static const List<String> _titles = [
    'Thị trường',
    'Danh mục',
    'Theo dõi',
    'AI Insight',
    'Tin tức',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final uid = FirebaseAuth.instance.currentUser?.uid;
      context.read<PortfolioProvider>().loadFor(uid);
    });
  }

  void _goTo(int tabIndex) {
    if (tabIndex == _index) return;
    setState(() => _index = tabIndex);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo.png',
              width: 24,
              height: 24,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.currency_bitcoin, size: 22),
            ),
            const SizedBox(width: 10),
            Text(_titles[_index], style: AppText.title(context, size: 19)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Tìm kiếm coin',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SearchPage()),
            ),
          ),
          IconButton(
            tooltip: 'Cài đặt',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: p.border),
        ),
      ),
      body: IndexedStack(
        index: _index,
        children: [
          Markets(
            onOpenWatchlist: () => _goTo(2),
            onOpenAI: () => _goTo(3),
          ),
          const PortfolioPage(),
          const Favorites(),
          const AIAssistantPage(),
          const CryptoNewsList(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _goTo,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.candlestick_chart_outlined),
              selectedIcon: Icon(Icons.candlestick_chart_rounded),
              label: 'Thị trường',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet_rounded),
              label: 'Danh mục',
            ),
            NavigationDestination(
              icon: Icon(Icons.star_outline_rounded),
              selectedIcon: Icon(Icons.star_rounded),
              label: 'Theo dõi',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome_rounded),
              label: 'AI Insight',
            ),
            NavigationDestination(
              icon: Icon(Icons.article_outlined),
              selectedIcon: Icon(Icons.article_rounded),
              label: 'Tin tức',
            ),
          ],
        ),
      ),
    );
  }
}
