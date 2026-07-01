import 'package:flutter/material.dart';
import '../models/user.dart';
import 'pantry_screen.dart';
import 'suggestions_screen.dart';
import 'analysis_screen.dart';
import 'settings_screen.dart';
import 'spoilage_alerts_screen.dart';
import 'chat_bot_screen.dart';
import 'meal_planner_screen.dart';
import 'nutrition_calculator_screen.dart';
import 'waste_analysis_screen.dart';
import 'profile_setup_screen.dart';
import 'health_risk_analysis_screen.dart';
import 'sustainability_score_screen.dart';
import 'shopping_list_screen.dart';

class HomeScreen extends StatefulWidget {
  final User user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = <Widget>[
      PantryScreen(userId: widget.user.uid),
      SuggestionsScreen(userId: widget.user.uid),
      AnalysisScreen(userId: widget.user.uid),
      SpoilageAlertsScreen(userId: widget.user.uid),
      SettingsScreen(userEmail: widget.user.email),
    ];
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gıda Takipçisi'),
        elevation: 0,
        backgroundColor: const Color(0xFF1F5D26),
        actions: [
          IconButton(
            icon: const Icon(Icons.smart_toy),
            onPressed: () => _navigateToScreen(
              ChatBotScreen(userId: widget.user.uid, user: widget.user),
            ),
            tooltip: 'AI Asistan',
          ),
          IconButton(
            icon: const Icon(Icons.restaurant_menu),
            onPressed: () => _navigateToScreen(
              MealPlannerScreen(userId: widget.user.uid, user: widget.user),
            ),
            tooltip: 'Yemek Planı',
          ),
          PopupMenuButton(
            itemBuilder: (context) => [
              PopupMenuItem(
                child: const Text('🏥 Sağlık Risk Analizi'),
                onTap: () => _navigateToScreen(
                  HealthRiskAnalysisScreen(userId: widget.user.uid),
                ),
              ),
              PopupMenuItem(
                child: const Text('🛒 Akıllı Alışveriş Listesi'),
                onTap: () => _navigateToScreen(
                  ShoppingListScreen(userId: widget.user.uid),
                ),
              ),
              PopupMenuItem(
                child: const Text('♻️ Sürdürülebilirlik'),
                onTap: () => _navigateToScreen(
                  SustainabilityScoreScreen(userId: widget.user.uid),
                ),
              ),
            ],
            icon: const Icon(Icons.more_vert),
            tooltip: 'Diğer AI Özellikleri',
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: _screens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Icon(Icons.kitchen), label: 'Dolap'),
          BottomNavigationBarItem(
            icon: Icon(Icons.restaurant),
            label: 'Öneriler',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.analytics), label: 'Analiz'),
          BottomNavigationBarItem(icon: Icon(Icons.warning), label: 'Uyarılar'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Ayarlar'),
        ],
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF1F5D26),
        unselectedItemColor: const Color(0xFF6B756B),
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: Container(
        color: Colors.white,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: Color(0xFF1F5D26)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.person,
                      size: 30,
                      color: Color(0xFF1F5D26),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.user.email,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (widget.user.dailyCalorieGoal != null)
                    Text(
                      'Hedef: ${widget.user.dailyCalorieGoal!.round()} kcal/gün',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            _buildDrawerItem(
              icon: Icons.smart_toy,
              title: 'AI Yemek Asistanı',
              onTap: () => _navigateToScreen(
                ChatBotScreen(userId: widget.user.uid, user: widget.user),
              ),
            ),
            _buildDrawerItem(
              icon: Icons.calendar_view_week,
              title: 'Akıllı Menü Planlayıcı',
              onTap: () => _navigateToScreen(
                MealPlannerScreen(userId: widget.user.uid, user: widget.user),
              ),
            ),
            _buildDrawerItem(
              icon: Icons.calculate,
              title: 'Kalori Hesaplama',
              onTap: () => _navigateToScreen(
                NutritionCalculatorScreen(userId: widget.user.uid, user: widget.user),
              ),
            ),
            _buildDrawerItem(
              icon: Icons.bar_chart,
              title: 'İsraf Analizi',
              onTap: () => _navigateToScreen(
                WasteAnalysisScreen(userId: widget.user.uid),
              ),
            ),
            _buildDrawerItem(
              icon: Icons.person,
              title: 'Beslenme Profili',
              onTap: () => _navigateToScreen(
                ProfileSetupScreen(userId: widget.user.uid),
              ),
            ),
            const Divider(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: const Text(
                'AI ÖZELLIKLERI',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ),
            _buildDrawerItem(
              icon: Icons.health_and_safety,
              title: '🏥 Sağlık Risk Analizi',
              onTap: () => _navigateToScreen(
                HealthRiskAnalysisScreen(userId: widget.user.uid),
              ),
            ),
            _buildDrawerItem(
              icon: Icons.shopping_cart,
              title: '🛒 Akıllı Alışveriş Listesi',
              onTap: () => _navigateToScreen(
                ShoppingListScreen(userId: widget.user.uid),
              ),
            ),
            _buildDrawerItem(
              icon: Icons.eco,
              title: '♻️ Sürdürülebilirlik Skoru',
              onTap: () => _navigateToScreen(
                SustainabilityScoreScreen(userId: widget.user.uid),
              ),
            ),
            const Divider(),
            _buildDrawerItem(
              icon: Icons.kitchen,
              title: 'Dolap',
              onTap: () => _selectTab(0),
            ),
            _buildDrawerItem(
              icon: Icons.restaurant,
              title: 'Tarif Önerileri',
              onTap: () => _selectTab(1),
            ),
            _buildDrawerItem(
              icon: Icons.analytics,
              title: 'Analiz',
              onTap: () => _selectTab(2),
            ),
            _buildDrawerItem(
              icon: Icons.warning,
              title: 'Son Kullanma Uyarıları',
              onTap: () => _selectTab(3),
            ),
            _buildDrawerItem(
              icon: Icons.settings,
              title: 'Ayarlar',
              onTap: () => _selectTab(4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: const Color(0xFF1F5D26)),
      title: Text(
        title,
        style: const TextStyle(color: Color(0xFF4F5D52), fontSize: 14),
      ),
      onTap: () {
        Navigator.pop(context); // Close drawer
        onTap();
      },
    );
  }

  void _navigateToScreen(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
  }

  void _selectTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }
}
