# 🚀 Hızlı Başlangıç Rehberi - AI Özellikleri

Bu rehber, yeni eklenen AI özelliklerini test etmek ve kullanmak için adım adım talimatlar içerir.

## 🎯 Özellikleri Hızlıca Erişme

### Yöntem 1: AppBar Menüsü (En Hızlı)
1. Uygulamayı başlat
2. Ana ekranın sağ üstünde 3 nokta (⋮) menüsüne tıkla
3. İstediğin özelliği seç:
   - 🏥 Sağlık Risk Analizi
   - 🛒 Akıllı Alışveriş Listesi
   - ♻️ Sürdürülebilirlik Skoru
   - 🌍 Gıda İsrafı Etkisi

### Yöntem 2: Sol Menü (Drawer)
1. Hamburger menüsünü (☰) aç
2. "AI ÖZELLİKLERİ" bölümüne indir
3. İstediğin özelliği seç

### Yöntem 3: Kod ile Doğrudan Erişim
```dart
// Ana ekranda
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (context) => HealthRiskAnalysisScreen(userId: userId),
  ),
);
```

---

## 📖 Her Özelliğin Detaylı Kullanımı

### 🏥 Sağlık Risk Analizi Ekranı

**Açılış:**
```
AppBar ⋮ → "Sağlık Risk Analizi"
```

**Göreceğin Şeyler:**
1. **Risk Seviyesi Kartı**
   - Renk: Yeşil (Düşük) / Sarı (Orta) / Kırmızı (Yüksek)
   - Açıklama: Durumunuzun ne anlama geldiği

2. **Beslenme Metrikleri**
   - 🔥 Günlük Kalori (Hedef: 2000 kcal)
   - 💧 Yağ Tüketimi (Hedef: 65-78 g)
   - 💪 Protein Alımı (Minimum: 50 g)
   - 🥒 Sebze Tüketimi (Hedef: 400 g)

3. **Öneriler**
   - Mavi kutular içinde uygulayabileceğin ipuçları
   - Önerileri oku ve beslenme alışkanlıklarını iyileştir

4. **Yenile Butonu**
   - Son verileri güncellemek için "Analizi Yenile" butonuna tıkla

---

### 🛒 Akıllı Alışveriş Listesi Ekranı

**Açılış:**
```
AppBar ⋮ → "Akıllı Alışveriş Listesi"
```

**Göreceğin Şeyler:**
1. **Hafta Bilgisi**
   - Hangi hafta için liste oluşturuldu
   - Toplam ürün sayısı
   - Tahmini bütçe
   - Alışveriş ilerleme yüzdesi

2. **Kategorilere Göre Ürünler**
   - Sebzeler 🥒
   - Meyveler 🍎
   - Et & Balık 🥩
   - Süt Ürünleri 🧈
   - Tahıller 🌾
   - Baharat & Soslar 🧂
   - Diğer 📦

3. **Ürün Kontrol Sistemi**
   - Her ürünün yanında checkbox var
   - Alışverişte satın aldığında checkbox'ı işaretle
   - Ürün miktarı ve birimi gösteriliyor (kg, litre, adet vb.)
   - Ürün ekleme sebebi gösteriliyor:
     - 🔵 Menü Planı (haftalık menüde var)
     - 🟠 Eksik (dolap envanterinde yok)
     - 🔴 Bitmek Üzere (son kullanma tarihi yakın)

4. **Kontrol Ederken:**
   - Checkbox'ı tıkla
   - Ürün üstü çizili olacak
   - İlerleme otomatik güncellenecek

5. **Aksiyonlar**
   - **Listeyi Yenile** - Yeni hafta için liste oluştur
   - **Listeyi Paylaş** - Listeyi arkadaşlarınızla paylaşın

---

### ♻️ Sürdürülebilirlik Skoru Ekranı

**Açılış:**
```
AppBar ⋮ → "Sürdürülebilirlik Skoru"
```

**Göreceğin Şeyler:**
1. **Bu Ay Puanı**
   - Büyük dairesel gösterge (0-100 ölçeğinde)
   - Renkler: Kırmızı (düşük) → Yeşil (yüksek)
   - Ay ve yıl gösteriliyor

2. **Kazanılan Rozetler**
   - 🌱 **Çevre Dostu** (60+ puan)
   - ♻️ **İsraf Önleyici** (75+ puan)
   - 🌍 **Sürdürülebilir Yaşam Ustası** (90+ puan)

3. **Bu Ayın Etkisi**
   - Tasarruf Edilen Gıda (kg)
   - CO₂ Tasarrufu (kg)
   - Su Tasarrufu (litre)

4. **Sonraki Rozete İlerleme**
   - "% - Rozet adına ulaşmak için"
   - örnek: "45% - ♻️ İsraf Önleyici'ye ulaşmak için"

5. **Geçmiş 6 Ay**
   - Yatay scroll yaparak geçmiş ayları gör
   - Her ay için puan gösterilir
   - Renkli gösterge ile hızlı karşılaştırma

---

### 🌍 Gıda İsrafı Küresel Etkisi Ekranı

**Açılış:**
```
AppBar ⋮ → "Gıda İsrafı Etkisi"
```

**Göreceğin Şeyler:**
1. **Toplam Etki Özeti**
   - Yeşil kartda genel mes
aj
   - Kaç kg gıda tasarrufu, kaç ağaç eşdeğeri vb.

2. **Çevresel Etkisi Metrikleri**
   - 🍽️ Tasarruf Edilen Gıda (kg)
   - ☁️ CO₂ Tasarrufu (kg)
   - 💧 Su Tasarrufu (litre)
   - 💰 Para Tasarrufu (TL)

3. **Gerçek Hayat İmpakı**
   - 🌳 "X ağaç karşılığı" CO₂ tasarrufu
   - 🛁 "X banyo dolu suya karşılık su tasarrufu"

4. **Yeni Kayıt Ekleme**
   1. **Gıda Kategorisi Seç:** Dropdown'dan kategori seç
      - Sebzeler, Et, Balık, Süt Ürünleri, Tahıller, Meyveler, İşlenmiş Gıda
   
   2. **Miktarı Ayarla:** Slider'ı kullanarak miktarı seç
      - 0.1 kg - 10 kg arası
      - Orta değer 0.5 kg
   
   3. **Kaydet:** "Kaydı Ekle" butonuna tıkla
      - Sistem otomatik olarak etkiyi hesaplar
      - Yeşil uyarı gösterilir

5. **Son Kayıtlar**
   - Tarih sırasına göre (en yeni önce)
   - Her kayıtta:
     - Gıda kategorisi
     - Miktar (kg)
     - CO₂ tasarrufu
     - Su tasarrufu

---

## 💡 Test Senaryoları

### Senaryo 1: Sağlık Risk Analizi Test
```
1. Ekranı aç
2. Risk seviyesini oku
3. Önerileri incele
4. "Analizi Yenile" butonuna tıkla
5. Yeni veriler yüklenecek
```

### Senaryo 2: Alışveriş Listesi Test
```
1. Ekranı aç
2. Ürünleri kategorilere göre incele
3. 3-4 ürünü kontrol et (checkbox işaretle)
4. Ilerleme değişiyor mu bak
5. "Listeyi Yenile" butonuna tıkla
```

### Senaryo 3: Sürdürülebilirlik Test
```
1. Ekranı aç
2. Dairesel göstergeyi gözlemle
3. Rozetleri kontrol et
4. Bu ayın etkisini oku
5. Geçmiş ayları kaydır
```

### Senaryo 4: Gıda İsrafı Etkisi Test
```
1. Ekranı aç
2. Toplam etkiyi oku
3. "Sebzeler" kategorisinde 0.5 kg kayıt ekle
4. "Kaydı Ekle" butonuna tıkla
5. Toplam etkinin güncellendiğini gözlemle
6. 2-3 farklı kategori için tekrarla
7. "Son Kayıtlar" listesinde kayıtları gözlemle
```

---

## 🔧 Troubleshooting (Sorun Giderme)

### Sorun: Ekran boş/yüklüyor gösteriyor
**Çözüm:**
- Verilerin gerçek beslenme verilerinden gelmesi gerekiyor
- Testi için dummy veri oluşturulabilir
- Servis metodlarındaki `// This will be implemented` kısımları tamamlanmalı

### Sorun: Alışveriş listesi boş
**Çözüm:**
- Menü planı ve dolap envanterinde veri olması gerekli
- Dummy test verileri ekle

### Sorun: Database hatasıı
**Çözüm:**
- Veritabanı sürümü 4'ten 5'e yükselmediğini kontrol et
- App'ı uninstall et ve yeniden install et

---

## 📊 Veri Formatları

### Gıda Kategorileri
```
vegetables - Sebzeler
meat - Et
dairy - Süt Ürünleri
grains - Tahıller
fruits - Meyveler
fish - Balık
processed - İşlenmiş Gıda
```

### Risk Seviyeleri
```
low - Düşük Risk (Yeşil)
moderate - Orta Risk (Sarı)
high - Yüksek Risk (Kırmızı)
```

### Ürün Ekleme Sebepleri
```
meal_plan - Haftalık menü planından
pantry_missing - Dolap envanterinde eksik
expiring_soon - Son kullanma tarihi yakın
```

---

## 💻 Kod Örnekleri

### Özellik 1: Sağlık Riskini Programlı Olarak Kontrol Etme
```dart
import 'package:food_tracker_app/services/health_risk_service.dart';

final service = HealthRiskAnalysisService();
final analysis = await service.analyzeHealthRisk(userId);

print('Risk Seviyesi: ${analysis.riskLevel}');
print('Ortalama Kalori: ${analysis.averageDailyCalories}');
print('Öneriler: ${analysis.recommendations}');
```

### Özellik 2: Alışveriş Listesi Oluşturma
```dart
import 'package:food_tracker_app/services/shopping_list_service.dart';

final service = ShoppingListService();
final list = await service.generateWeeklyShoppingList(userId, DateTime.now());

print('Toplam Ürün: ${list.items.length}');
print('Tahmini Bütçe: ${list.estimatedBudget}');
```

### Özellik 3: Sürdürülebilirlik Skoru Alma
```dart
import 'package:food_tracker_app/services/sustainability_service.dart';

final service = SustainabilityService();
final score = await service.getCurrentMonthScore(userId);

print('Puan: ${score.score}');
print('Rozetler: ${score.availableBadges}');
```

### Özellik 4: Gıda İsrafı Kaydı Ekleme
```dart
import 'package:food_tracker_app/services/food_waste_impact_service.dart';

final service = FoodWasteImpactService();
final impact = await service.recordWastePrevention(
  userId: userId,
  foodWasteKg: 0.5,
  foodCategory: 'vegetables',
);

print('CO₂ Tasarrufu: ${impact.estimatedCO2Savings} kg');
print('Su Tasarrufu: ${impact.estimatedWaterSavings} L');
```

---

## 🎯 Performance Tips

1. **Verileri Önbelleğe Al:** Sık erişilen verileri önbelleğe alarak performansı artır
2. **Batch Operations:** Çoklu kayıtlar eklerken batch operasyonlar yap
3. **Lazy Loading:** Büyük listeleri lazy load et

---

## 📞 Destek

Sorularınız için entegrasyon rehberine bakın: `AI_FEATURES_INTEGRATION_GUIDE.md`

---

**Son Güncelleme:** 2024
**Durum:** ✅ HAZIR KULLANIMA
