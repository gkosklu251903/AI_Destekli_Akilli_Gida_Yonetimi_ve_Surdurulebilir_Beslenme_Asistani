# AI Sağlık Risk Analizi Modülü - Entegrasyon Rehberi

Bu belge, eklenen dört yeni AI özelliğinin nasıl kullanılacağını açıklamaktadır.

## Eklenen Özellikler

### 1. AI Sağlık Risk Analizi (Health Risk Analysis)
**Dosyalar:**
- Model: `lib/models/health_risk_analysis.dart`
- Service: `lib/services/health_risk_service.dart`
- UI Screen: `lib/screens/health_risk_analysis_screen.dart`

**Özellikler:**
- Günlük kalori tüketimi analizi
- Yağ oranı değerlendirmesi
- Protein alımı kontrolü
- Sebze tüketimi takibi
- Risk seviyesi belirleme (düşük, orta, yüksek)
- Kişiselleştirilmiş sağlık önerileri

**Veritabanı Tablosu:** `health_risk_analysis`

**Kullanım:**
```dart
HealthRiskAnalysisService service = HealthRiskAnalysisService();
HealthRiskAnalysis analysis = await service.analyzeHealthRisk(userId);
```

---

### 2. AI Akıllı Alışveriş Listesi (Smart Shopping List)
**Dosyalar:**
- Model: `lib/models/shopping_list.dart`
- Service: `lib/services/shopping_list_service.dart`
- UI Screen: `lib/screens/shopping_list_screen.dart`

**Özellikler:**
- Haftalık menü planına dayalı otomatik alışveriş listesi oluşturma
- Dolaptaki ürünler kontrol edilerek eksik malzemeleri tespit etme
- Ürünleri otomatik olarak kategorilendirme (Sebzeler, Et, Süt Ürünleri, vb.)
- Tahmini bütçe hesaplama
- Alışveriş listesini kategoriye göre organize etme
- Son kulllanma tarihi yaklaşan ürünleri uyarı olarak ekleme

**Veritabanı Tabloları:**
- `shopping_lists`
- `shopping_list_items`

**Kullanım:**
```dart
ShoppingListService service = ShoppingListService();
ShoppingList list = await service.generateWeeklyShoppingList(userId, weekDate);
```

---

### 3. Sürdürülebilirlik Skoru ve Rozet Sistemi (Sustainability Score & Badges)
**Dosyalar:**
- Model: `lib/models/sustainability_score.dart`
- Service: `lib/services/sustainability_service.dart`
- UI Screen: `lib/screens/sustainability_score_screen.dart`

**Özellikler:**
- Aylık sürdürülebilirlik puanı hesaplama (0-100 ölçeğinde)
- Gıda israfı azaltma metriği
- Su tasarrufu takibi
- Karbon emisyon tasarrufu hesaplama
- Üç seviye rozet sistemi:
  - 🌱 Çevre Dostu (60+ puan)
  - ♻️ İsraf Önleyici (75+ puan)
  - 🌍 Sürdürülebilir Yaşam Ustası (90+ puan)
- 6 aylık trend analizi
- Sonraki rozete ilerleme göstergesi

**Veritabanı Tablosu:** `sustainability_scores`

**Kullanım:**
```dart
SustainabilityService service = SustainabilityService();
SustainabilityScore monthlyScore = await service.getCurrentMonthScore(userId);
List<SustainabilityScore> history = await service.getMonthlyHistory(userId, 6);
```

---

### 4. Gıda İsrafı Küresel Etkisi Modülü (Food Waste Impact)
**Dosyalar:**
- Model: `lib/models/food_waste_impact.dart`
- Service: `lib/services/food_waste_impact_service.dart`
- UI Screen: `lib/screens/food_waste_impact_screen.dart`

**Özellikler:**
- Gıda israfını kayıt etme
- Otomatik çevresel etki hesaplama:
  - CO₂ tasarrufu (kg)
  - Su tasarrufu (litre)
  - Ekonomik tasarruf (TL)
- Gıda kategorisine göre etkiyi özelleştirme (sebzeler, et, süt ürünleri, vb.)
- Ağaç eşdeğeri (CO₂ tasarrufu)
- Banyo dolu su eşdeğeri (su tasarrufu)
- Toplam etki özeti
- Kategori bazında etki analizi
- Geçmiş kayıtların görüntülenmesi

**Veritabanı Tablosu:** `food_waste_impacts`

**Çevresel Etki Faktörleri:**
- Sebzeler: 0.5 kg CO₂, 200 L su, 15 TL
- Et: 27 kg CO₂, 15,000 L su, 80 TL
- Süt Ürünleri: 1.23 kg CO₂, 1,000 L su, 25 TL
- Tahıller: 0.3 kg CO₂, 1,500 L su, 10 TL
- Meyveler: 0.4 kg CO₂, 300 L su, 20 TL
- Balık: 5 kg CO₂, 10,000 L su, 80 TL
- İşlenmiş Gıda: 2 kg CO₂, 500 L su, 30 TL

**Kullanım:**
```dart
FoodWasteImpactService service = FoodWasteImpactService();
FoodWasteImpact impact = await service.recordWastePrevention(
  userId: userId,
  foodWasteKg: 0.5,
  foodCategory: 'vegetables',
);
GlobalImpactSummary summary = await service.calculateGlobalImpact(userId);
```

---

## Veritabanı Şeması

### Yeni Tablolar (Sürüm 5)

```sql
-- Sağlık Risk Analizi
CREATE TABLE health_risk_analysis (
  id INTEGER PRIMARY KEY,
  userId INTEGER,
  analysisDate TEXT,
  averageDailyCalories REAL,
  averageDailyFat REAL,
  averageDailyProtein REAL,
  averageDailyVegetables REAL,
  riskLevel TEXT,
  recommendations TEXT,
  daysAnalyzed INTEGER
);

-- Alışveriş Listesi
CREATE TABLE shopping_lists (
  id INTEGER PRIMARY KEY,
  userId INTEGER,
  generatedDate TEXT,
  forWeekStarting TEXT,
  estimatedBudget REAL,
  isActive INTEGER
);

CREATE TABLE shopping_list_items (
  id INTEGER PRIMARY KEY,
  shoppingListId INTEGER,
  itemName TEXT,
  quantity REAL,
  unit TEXT,
  category TEXT,
  isChecked INTEGER,
  reason TEXT
);

-- Sürdürülebilirlik Skoru
CREATE TABLE sustainability_scores (
  id INTEGER PRIMARY KEY,
  userId INTEGER,
  month TEXT,
  score REAL,
  foodWasteReduced REAL,
  waterSaved REAL,
  carbonEmissionsSaved REAL,
  achievedBadges TEXT
);

-- Gıda İsrafı Etkisi
CREATE TABLE food_waste_impacts (
  id INTEGER PRIMARY KEY,
  userId INTEGER,
  recordDate TEXT,
  foodWasteKg REAL,
  estimatedCO2Savings REAL,
  estimatedWaterSavings REAL,
  estimatedMoneySavings REAL,
  foodCategory TEXT,
  notes TEXT
);
```

---

## Arayüz Entegrasyonu

### Ana Ekran (Home Screen) Güncellemeleri

1. **AppBar Menüsü:** Ana ekramın üst kısmındaki "Diğer AI Özellikleri" menüsü aracılığıyla dört yeni özelliğe erişim

2. **Sekmeler:** Sol menüdeki yeni "AI ÖZELLİKLERİ" adlı bölümde:
   - 🏥 Sağlık Risk Analizi
   - 🛒 Akıllı Alışveriş Listesi
   - ♻️ Sürdürülebilirlik Skoru
   - 🌍 Gıda İsrafı Etkisi

---

## Ekranlar ve Navigasyon

### Sağlık Risk Analizi Ekranı
- **Rota:** `HealthRiskAnalysisScreen(userId: userId)`
- **Gösteriler:**
  - Risk seviyesi kartı (renk kodlu)
  - Beslenme metrikleri (kalori, yağ, protein, sebze)
  - Kişiselleştirilmiş öneriler
  - Analizi yenile butonu

### Alışveriş Listesi Ekranı
- **Rota:** `ShoppingListScreen(userId: userId)`
- **Gösteriler:**
  - Hafta aralığı ve ilerleme
  - Ürünlerin kategori bazında listelenmesi
  - Kontrol biliş (checkbox) sistemi
  - Ürün ekleme tamanı ve sebebi
  - Listeyi yenile ve paylaş butonları

### Sürdürülebilirlik Skoru Ekranı
- **Rota:** `SustainabilityScoreScreen(userId: userId)`
- **Gösteriler:**
  - Dairesel ilerleme göstergesi (0-100)
  - Kazanılan rozetler
  - Bu ay etkisi (gıda, CO₂, su)
  - Sonraki rozete ilerleme
  - 6 aylık trend grafı

### Gıda İsrafı Etkisi Ekranı
- **Rota:** `FoodWasteImpactScreen(userId: userId)`
- **Gösteriler:**
  - Toplam çevresel etki özeti
  - Çevresel etkisi metrikleri
  - Gerçek hayat eşdeğerleri (ağaç, banyo)
  - Yeni kayıt ekleme formu (kategori, miktar)
  - Son kayıtların listesi

---

## Hizmet Kullanımı Örnekleri

### Sağlık Risk Analizi Kullanım
```dart
final service = HealthRiskAnalysisService();

// Yeni analiz oluştur
final analysis = await service.analyzeHealthRisk(userId);

// Analizi veritabanına kaydet
await service.saveAnalysis(analysis);

// Geçmiş analizleri al
final history = await service.getAnalysisHistory(userId);

// Detaylı önerileri al
final recommendations = service.getDetailedRecommendations(analysis);
```

### Alışveriş Listesi Kullanım
```dart
final service = ShoppingListService();

// Bu hafta için alışveriş listesi oluştur
final monday = DateTime.now().subtract(Duration(days: DateTime.now().weekday - 1));
final shoppingList = await service.generateWeeklyShoppingList(userId, monday);

// Kategorilere göre öğeleri getir
final itemsByCategory = shoppingList.itemsByCategory;

// Tahmini bütçeyi hesapla
final budget = service.calculateEstimatedBudget(shoppingList.items);
```

### Sürdürülebilirlik Skoru Kullanım
```dart
final service = SustainabilityService();

// Bu ay puanını hesapla
final monthScore = await service.getCurrentMonthScore(userId);

// Rozetleri belirle
final badges = monthScore.availableBadges;

// Sonraki rozete ilerlemeyi göster
final progress = service.getProgressToNextBadge(monthScore.score);
```

### Gıda İsrafı Etkisi Kullanım
```dart
final service = FoodWasteImpactService();

// Gıda israfını kaydet
final impact = await service.recordWastePrevention(
  userId: userId,
  foodWasteKg: 0.5,
  foodCategory: 'vegetables',
);

// Toplam etkiyi hesapla
final summary = await service.calculateGlobalImpact(userId);

// İlerleme mesajını al
final insight = service.getImpactInsight(summary);
```

---

## Sonraki Adımlar (Opsiyonel Iyileştirmeler)

1. **Real Nutrition Data Integration:**
   - Gerçek beslenme verilerinin analiz edilerek Sağlık Risk Analizi güncellenmesi
   - Uygulamada takip edilen gıdalardan otomatik veri çekme

2. **Database Persistence:**
   - Servis methodlarındaki `// This will be implemented...` yorumlarının tamamlanması
   - Veritabanı CRUD işlemlerinin gerçek uygulanması

3. **Advanced Analytics:**
   - Trend analizi grafikleri
   - Tahmine dayalı modeller
   - Makine öğrenmesi entegrasyonu

4. **Notifications:**
   - Su tasarrufu hedeflerine ulaşıldığında bildirimler
   - Yeni rozetler kazanıldığında kutlamalar
   - Sağlık uyarıları

5. **Social Features:**
   - Arkadaşlarla sürdürülebilirlik skoru paylaşımı
   - Rekabetçi tablosu
   - Ortak challenge'lar

---

**Not:** Tüm dosyalar Türkçe arayüz ve yorum ile oluşturulmuştur. Veritabanı sürümü 4'ten 5'e yükseltilmiştir ve uygulamanın ilk başlatılışında otomatik olarak yeni tablolar oluşturulacaktır.
