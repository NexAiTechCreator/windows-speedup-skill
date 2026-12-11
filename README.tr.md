<p align="center">
  <img src="assets/banner.png" alt="Windows Speedup Skill - NexAiTech" width="100%">
</p>

<p align="center">
  <b>Yapay zekâ ajanın Windows'u güvenle hızlandırır, her adımda senin onayınla.</b><br>
  Salt okunur tarama → tıklanabilir sorular → ölçülebilir hedefler → tek onay → geri yükleme noktası → bitti.
</p>

<p align="center">
  <a href="https://github.com/NexAiTechCreator/windows-speedup-skill/releases/latest"><img alt="Son sürüm" src="https://img.shields.io/github/v/release/NexAiTechCreator/windows-speedup-skill?color=6366F1"></a>
  <a href="LICENSE"><img alt="Lisans: MIT" src="https://img.shields.io/badge/license-MIT-6366F1"></a>
</p>

<p align="center">
  <a href="README.md">English</a>
</p>

---

## ✨ 1.1.0'da neler yeni

- 🔓 **Ajanı yönetici olarak açmana gerek yok.** Her aşamada Windows bir kez izin ister, sonuç doğrudan ajana döner.
- 🤝 **Farklı ajanlarda güvenilir çalışır.** Claude Code ve Antigravity'de test edildi.
- 💬 **Sade dil:** Teknik terim yok. Güvenlik kuralları skill'in içinde.

Ayrıntılar için [CHANGELOG](CHANGELOG.md).

## Farkı ne?

Çoğu "PC hızlandırma" scripti 200 ayarı birden değiştirir ve en iyisini umar. Bu skill ise dikkatli bir teknisyen gibi çalışır:

| Sıradan debloat scriptleri | Windows Speedup Skill |
|---|---|
| Her şeyi aynı anda değiştirir | **Önce tarar** (salt okunur), sadece *senin* bilgisayarında olanları sorar |
| Herkese aynı ayarlar | **Bilgisayarı nasıl kullandığını sorar** (oyun, yazılım, ofis, tasarım), ihtiyacın olanı korur |
| "Bana güven, hızlandı" | **Ölçülebilir hedef koyar** (ör. açılış 43 sn → 20 sn) ve gerçek sonucu gösterir |
| Defender'ı, Update'i, servisleri kapatır | **Güvenlik özelliklerine, servislere toplu olarak, BIOS'a ve firmware'e asla dokunmaz** |
| Geri alması zordur | **Önce geri yükleme noktası ve yedek alır.** Her değişikliğin geri alma adımı yazılıdır. |

## 🚀 Hızlı başlangıç

**Claude Code (plugin, önerilen):**
```text
/plugin install windows-speedup --marketplace NexAiTechCreator/windows-speedup-skill
```
Ardından sadece şunu yaz: **"Bilgisayarımı hızlandır"**.

**Claude Code, Antigravity, Codex veya başka bir ajan (clone ile):**
```bash
git clone https://github.com/NexAiTechCreator/windows-speedup-skill.git
```
Klasörü ajanında aç ve şunu yaz:
> Read AGENTS.md and follow skills/pc-speedup/SKILL.md. Bilgisayarımı hızlandır.

Ajan seninle senin dilinde konuşur.

> 💡 Ajanı yönetici olarak açmana gerek yok. Yetki gerektiğinde (tam tarama, değişikliklerin uygulanması, sürücüler) Windows **her aşamada bir kez** izin ister. *Evet*'e basman yeterli; sonuçlar doğrudan ajana döner.

## 🧭 Nasıl çalışır?

**1. aşama: Temizlik ve ayarlar**
- **Tarama:**
  - donanım
  - disk sağlığı ve hataları
  - sıcaklıklar
  - açılışı yavaşlatanlar
  - açılış programları ve Windows uygulamaları
  - ayarlar
- **Sorular:**
  - kullanım alanın ve neyin hızlanmasını istediğin
  - açılışta başlayacak programlar
  - her Windows uygulaması için dokunma, kapat veya sil
  - görsel efektler, oyun ayarları, güç planı, hızlı başlatma
  - ipuçları ve reklamlar, görev çubuğu, sağ tık menüsü
- **Uygulama:** Önce geri yükleme noktası ve yedek alınır. Sonra değişiklikler tek tek uygulanır, her biri doğrulanır. Bir hata olursa işlem durur.
- **Özet:** 5 satırlık bir özet ve hedef tablosu.

**2. aşama: Sürücüler (isteğe bağlı)**
- **Hızlı kontrol (birkaç saniye, internetsiz):** Sürücülerin yaşına bakar.
- **Detaylı kontrol (1–2 dk):** Ekran kartı, ses ve ağ kartı için Windows Update kataloğunda *daha yeni* sürücü arar. İndirme boyutunu gösterir, sadece seçtiklerini kurar.

## 🛡️ Asla yapmadıkları

- ❌ Defender'ı, Windows Update'i, UAC'yi veya herhangi bir güvenlik özelliğini kapatmak
- ❌ Registry temizleyici ya da "her şeyi sil" scriptleri çalıştırmak
- ❌ Servisleri toplu olarak kapatmak
- ❌ BIOS/UEFI'ye, firmware'e, overclock ayarlarına, işlemci veya chipset sürücülerine dokunmak
- ❌ Windows sistem güncellemelerini kurmak, aramak veya anlatmak
- ❌ Ekran kartı panelinin ayarlarını değiştirmek
- ❌ Kişisel bilgi sormak (ad, e-posta, hesap)
- ❌ Onayın olmadan **hiçbir şey** yapmak

## 📊 Gerçek sonuçlar

Bir test bilgisayarında (Windows 11, Ryzen 9, NVMe SSD) 1. aşamanın sonuçları:
- 3,5 GB geçici dosya temizlendi.
- İstenmeyen 18 Windows uygulama paketi kaldırıldı.
- İpuçları ve reklamlar kapatıldı. Uygulama bildirimleri açık kaldı.
- NVMe disk hataları **ayar yapılmadan önce** tespit edilip bildirildi.
- Sürücülerin güncel olduğu doğrulandı. Katalogdaki *daha eski* bir sürücü doğru şekilde atlandı.
- Uygulama sırasında **0 hata** oluştu.

## 🔒 Gizlilik

Tarama raporları ve yedekler senin bilgisayarında kalır. Clone ile kullanırsan `output/` klasöründe durur ve git'e girmez. Plugin ile kullanırsan `%LOCALAPPDATA%\pc-speedup` klasöründe durur. Kullanıcı adın gizlenir. Hiçbir veri dışarı gönderilmez. Tek istisna isteğe bağlı detaylı sürücü kontrolü: o, Windows Update sürücü kataloğunu sorgular.

## ⚠️ Sorumluluk reddi

Kullanım riski sana aittir. Skill temkinli tasarlandı: önce geri yükleme noktası alır, yedekler, değişiklikler geri alınabilir. Yine de hiçbir araç her bilgisayar için garanti veremez. Önemli verilerini yedekle.

---

<p align="center">
  <img src="assets/logo.svg" width="40" alt="NexAiTech"><br>
  <b>NexAiTech</b> tarafından · <a href="LICENSE">MIT Lisansı</a>
</p>
