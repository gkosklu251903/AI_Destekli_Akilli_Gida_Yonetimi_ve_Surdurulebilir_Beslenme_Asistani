import 'package:flutter/material.dart';
import '../models/sustainability_score.dart';
import '../services/sustainability_service.dart';
import '../database/db_helper.dart';

class SustainabilityScoreScreen extends StatefulWidget {
  final String userId;

  const SustainabilityScoreScreen({super.key, required this.userId});

  @override
  State<SustainabilityScoreScreen> createState() =>
      _SustainabilityScoreScreenState();
}

class _SustainabilityScoreScreenState extends State<SustainabilityScoreScreen> {
  final SustainabilityService _service = SustainabilityService();
  late Future<SustainabilityScore> _scoreFuture;
  late Future<List<SustainabilityScore>> _historyFuture;
  List<String> _claimedRewards = [];
  Map<String, String> _rewardPins = {};

  @override
  void initState() {
    super.initState();
    _scoreFuture = _service.getCurrentMonthScore(widget.userId);
    _historyFuture = _service.getMonthlyHistory(widget.userId, 6);
    _loadClaimedRewards();
  }

  Future<void> _loadClaimedRewards() async {
    // Temporary reset for the dietitian reward as requested
    await DatabaseHelper().deleteClaimedReward(widget.userId, 'reward_dietitian_3');
    
    final rewards = await DatabaseHelper().getClaimedRewards(widget.userId);
    final Map<String, String> pins = {};
    for (String rewardId in rewards) {
      final pin = await DatabaseHelper().getRewardPin(widget.userId, rewardId);
      if (pin != null) pins[rewardId] = pin;
    }

    if (mounted) {
      setState(() {
        _claimedRewards = rewards;
        _rewardPins = pins;
      });
    }
  }

  Future<void> _claimReward(String rewardId) async {
    if (_claimedRewards.contains(rewardId)) return;
    
    // Generate random 6-digit PIN
    final String pinCode = (100000 + (DateTime.now().millisecondsSinceEpoch % 900000)).toString();

    await DatabaseHelper().claimReward(widget.userId, rewardId, pinCode: pinCode);
    await _loadClaimedRewards();
    
    if (mounted) {
      // Find the badge data to show the pin modal
      final badge = SustainabilityService.badgeLevels.firstWhere((b) => b['reward']['id'] == rewardId);
      _showPinModal(badge, pinCode);
    }
  }

  void _showPinModal(Map<String, dynamic> badge, String pinCode) {
    final reward = badge['reward'];
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 64),
            const SizedBox(height: 16),
            const Text(
              'Tebrikler!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '${reward['title']} ödülünü kazandınız.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Column(
                children: [
                  const Text(
                    'PİN KODUNUZ',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    pinCode,
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 10,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              reward['redemptionMessage'] ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.blue,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Bu kodu kaydediniz veya ekran görüntüsü alınız.',
              style: TextStyle(fontSize: 11, color: Colors.grey, fontStyle: FontStyle.italic),
            ),
            const SizedBox(height: 16),
          ],
        ),
        actions: [
          Center(
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 12),
              ),
              child: const Text('Tamam'),
            ),
          ),
        ],
        actionsPadding: const EdgeInsets.only(bottom: 20),
      ),
    );
  }

  void _showRewardModal(Map<String, dynamic> badge) {
    final reward = badge['reward'];
    final rewardId = reward['id'];
    final bool isClaimed = _claimedRewards.contains(rewardId);
    final String? pinCode = _rewardPins[rewardId];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 🖼️ Ödül görseli
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _getRewardColor(reward['color']).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Text(
                reward['icon'],
                style: const TextStyle(fontSize: 72),
              ),
            ),
            const SizedBox(height: 20),
            
            // 🏷️ Ödül adı
            Text(
              reward['title'],
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            
            // 📝 Kısa açıklama
            Text(
              reward['description'],
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),

            if (isClaimed && pinCode != null) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: Column(
                  children: [
                    const Text(
                      'PİN KODUNUZ',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      pinCode,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 8,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                reward['redemptionMessage'] ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.blue,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
            ] else ...[
              const SizedBox(height: 8),
            ],
            
            // 🎯 Kazanım nedeni
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withOpacity(0.1)),
              ),
              child: Text(
                '“${badge['name']} rozetini kazandığın için bu ödül senin!”',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.green,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat', style: TextStyle(color: Colors.grey)),
          ),
          if (!isClaimed)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _claimReward(rewardId);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Talep Et', style: TextStyle(fontWeight: FontWeight.bold)),
            )
          else
            const ElevatedButton(
              onPressed: null,
              child: Text('Alındı'),
            ),
        ],
        actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }

  Color _getRewardColor(String colorName) {
    switch (colorName) {
      case 'orange': return Colors.orange;
      case 'blue': return Colors.blue;
      case 'brown': return Colors.brown;
      case 'red': return Colors.red;
      case 'purple': return Colors.purple;
      case 'teal': return Colors.teal;
      case 'indigo': return Colors.indigo;
      case 'green': return Colors.green;
      default: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sürdürülebilirlik Skoru'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Current Month Score
            FutureBuilder<SustainabilityScore>(
              future: _scoreFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Hata: ${snapshot.error}'));
                }

                final score = snapshot.data!;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Score Display
                    Center(
                      child: Column(
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 160,
                                height: 160,
                                child: CircularProgressIndicator(
                                  value: score.score / 100,
                                  strokeWidth: 8,
                                  backgroundColor: Colors.grey[200],
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    _getScoreColor(score.score),
                                  ),
                                ),
                              ),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    score.score.toStringAsFixed(0),
                                    style: const TextStyle(
                                      fontSize: 48,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const Text(
                                    'Aylık Skor',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.green.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.stars, color: Colors.amber),
                                const SizedBox(width: 8),
                                Text(
                                  'Toplam XP: ${score.totalXP.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Badges
                    if (score.availableBadges.isNotEmpty)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kazanılan Rozetler',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: score.availableBadges.map((badge) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0x1A4CAF50),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.green,
                                    width: 2,
                                  ),
                                ),
                                child: Text(
                                  badge,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),

                    // Rewards Section
                    const Text(
                      'Ödüller',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildSubScoreBreakdown(score),
                    const SizedBox(height: 24),
                    _buildBadgeLevelsGrid(score.totalXP),
                    const SizedBox(height: 24),
                    ..._buildRewardsSection(score),
                    const SizedBox(height: 24),

                    // Impact Metrics
                    const Text(
                      'Bu Ayki Etkisi',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),

                    _buildImpactCard(
                      'Tasarruf Edilen Gıda',
                      '${score.foodWasteReduced.toStringAsFixed(1)} kg',
                      Icons.restaurant,
                      Colors.orange,
                    ),
                    const SizedBox(height: 12),

                    _buildImpactCard(
                      'CO₂ Tasarrufu',
                      '${score.carbonEmissionsSaved.toStringAsFixed(1)} kg',
                      Icons.cloud,
                      Colors.blue,
                    ),
                    const SizedBox(height: 12),

                    _buildImpactCard(
                      'Su Tasarrufu',
                      '${score.waterSaved.toStringAsFixed(0)} litre',
                      Icons.water_drop,
                      Colors.cyan,
                    ),
                    const SizedBox(height: 24),

                    // Progress to next badge
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0x1A2196F3),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info, color: Colors.blue),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _service.getProgressToNextBadge(score),
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 32),

            // History
            const Text(
              'Geçmiş 6 Ay',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            FutureBuilder<List<SustainabilityScore>>(
              future: _historyFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError || snapshot.data == null) {
                  return const Text('Geçmiş veriler yüklenemedi');
                }

                final history = snapshot.data!;

                if (history.isEmpty) {
                  return const Text('Henüz geçmiş veriler yok');
                }

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: history.map((score) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Container(
                          width: 120,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0x1A9E9E9E),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                score.monthName.split(' ').first,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                score.score.toStringAsFixed(0),
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: _getScoreColor(score.score),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildRewardsSection(SustainabilityScore scoreObj) {
    return SustainabilityService.badgeLevels.map((level) {
      final reward = level['reward'];
      final rewardId = reward['id'];
      final bool isUnlocked = scoreObj.totalXP >= level['score'];
      final bool isClaimed = _claimedRewards.contains(rewardId);
      final Color color = _getRewardColor(reward['color']);

      return Card(
        elevation: isUnlocked ? (isClaimed ? 0 : 2) : 0,
        color: isUnlocked ? (isClaimed ? Colors.grey[50] : Colors.white) : Colors.grey[100],
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isUnlocked ? color.withOpacity(0.3) : Colors.transparent,
            width: 1,
          ),
        ),
        child: ListTile(
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isUnlocked ? color.withOpacity(isClaimed ? 0.05 : 0.1) : Colors.grey[300],
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Opacity(
              opacity: isUnlocked ? 1.0 : 0.3,
              child: Text(
                reward['icon'],
                style: const TextStyle(
                  fontSize: 24,
                ),
              ),
            ),
          ),
          title: Text(
            reward['title'],
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isUnlocked ? (isClaimed ? Colors.grey : Colors.black87) : Colors.grey,
              decoration: isClaimed ? TextDecoration.lineThrough : null,
            ),
          ),
          subtitle: Text(
            isUnlocked 
                ? (isClaimed ? 'Bu ödül alındı.' : reward['description'])
                : 'Kilidini açmak için: ${level['name']} rozeti gerekli',
            style: TextStyle(
              color: isUnlocked ? (isClaimed ? Colors.grey[400] : Colors.black54) : Colors.grey[400],
              fontSize: 12,
            ),
          ),
          trailing: isClaimed
              ? const Icon(Icons.check_circle, color: Colors.blue)
              : (isUnlocked
                  ? Icon(Icons.card_giftcard, color: color)
                  : const Icon(Icons.lock, color: Colors.grey, size: 20)),
          onTap: isUnlocked ? () => _showRewardModal(level) : null,
        ),
      );
    }).toList();
  }

  Widget _buildImpactCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 90) return Colors.green;
    if (score >= 75) return Colors.lightGreen;
    if (score >= 60) return Colors.orange;
    return Colors.red;
  }

  Widget _buildBadgeLevelsGrid(double currentScore) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Sürdürülebilirlik Yolculuğu',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const SizedBox(height: 8),
        const Text(
          'Skorunuz arttıkça yeni ünvanlar ve rozetler kazanırsınız.',
          style: TextStyle(fontSize: 13, color: Colors.grey),
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            childAspectRatio: 0.65, // Increased height ratio to avoid overflow
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemCount: SustainabilityService.badgeLevels.length,
          itemBuilder: (context, index) {
            final level = SustainabilityService.badgeLevels[index];
            final bool isUnlocked = currentScore >= level['score'];
            final bool isClaimed = _claimedRewards.contains(level['reward']['id']);
            
            return Column(
              children: [
                Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isUnlocked ? Colors.green.withOpacity(0.1) : Colors.grey[200],
                        shape: BoxShape.circle,
                        border: isUnlocked ? Border.all(color: Colors.green, width: 2) : null,
                      ),
                      child: Opacity(
                        opacity: isUnlocked ? 1.0 : 0.3,
                        child: Text(
                          level['icon'],
                          style: const TextStyle(
                            fontSize: 24,
                          ),
                        ),
                      ),
                    ),
                    if (isUnlocked)
                      Positioned(
                        right: -4,
                        top: -4,
                        child: GestureDetector(
                          onTap: () => _showRewardModal(level),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: isClaimed ? Colors.blue : Colors.orange,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: Icon(
                              isClaimed ? Icons.check : Icons.card_giftcard,
                              size: 10,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  level['name'],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: isUnlocked ? FontWeight.bold : FontWeight.normal,
                    color: isUnlocked ? Colors.black87 : Colors.grey,
                  ),
                ),
                Text(
                  level['score'] >= 1000 ? '${(level['score'] / 1000).toInt()}K' : '${level['score']}',
                  style: TextStyle(
                    fontSize: 9,
                    color: isUnlocked ? Colors.green : Colors.grey,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildSubScoreBreakdown(SustainabilityScore score) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey[200]!),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Skor Bileşenleri',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 16),
            _buildScoreItem('İsraf Skoru', score.wasteScore, Colors.red, 0.4),
            _buildScoreItem('Beslenme Skoru', score.nutritionScore, Colors.green, 0.2),
            _buildScoreItem('Alışveriş Skoru', score.shoppingScore, Colors.blue, 0.2),
            _buildScoreItem('Dolap Verimliliği', score.pantryEfficiency, Colors.orange, 0.2),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreItem(String label, double value, Color color, double weight) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 13, color: Colors.black54)),
              Text(
                '${value.toStringAsFixed(0)}/100 (Ağırlık: %${(weight * 100).toInt()})',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value / 100,
              backgroundColor: color.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }
}
