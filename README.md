# EEG-to-Sine & Real-Time Neurological Pattern Alert System (MATLAB / Simulink)

[![MATLAB](https://img.shields.io/badge/MATLAB-Simulink-0076A8?logo=mathworks)](https://www.mathworks.com/)
[![Toolboxes](https://img.shields.io/badge/Extra%20Toolboxes-None%20Required-2EA44F)](#kurulum-ve-calistirma)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Ham beyin sinyallerini (**EEG**) gürültüden arındırarak saf **sinüs dalgalarına** dönüştüren ve aynı zamanda **6 farklı nörolojik EEG örüntüsünü gerçek zamanlı tanımlayıp uyarı üreten**, **ek toolbox gerektirmeyen** (yalnızca temel MATLAB + Simulink ile çalışan) uçtan uca bir Simulink projesidir.

> **Tıbbi Uyarı (Disclaimer):** Bu proje yalnızca **eğitim, araştırma ve sinyal işleme prototipleme** amaçlıdır. Klinik tanı, tıbbi izleme veya sağlık kararı vermek için kullanılamaz.

---

## Özellikler

- **Sıfır Ek Toolbox Bağımlılığı:** Signal Processing veya DSP System Toolbox gerektirmez.
- **Programatik Simulink Modeli:** `eeg_to_sine.slx` dosyası `build_eeg_to_sine_model.m` ile her MATLAB sürümünde temiz şekilde sıfırdan oluşturulur.
- **Ön İşleme:** 50 Hz şebeke paraziti bastırma (Notch) + 0.5–45 Hz EEG bant geçiren filtre.
- **Çift Modlu Sinüs Dönüşümü:**
  - **Yol A (5 Bant Sinüs Sentezi):** Delta, Theta, Alpha, Beta ve Gamma bantlarının zarf çıkarımı ile ayrı saf sinüsler + toplam sentez.
  - **Yol B (Baskın Frekans Saf Sinüs):** Kayar pencereli FFT + parabolik tepe interpolasyonu + faz akümülatörü ile kesintisiz tekil sinüs.
- **6 Sınıflı Nörolojik Örüntü Tanıma ve Gerçek Zamanlı Uyarı:** 2 saniyelik kayar pencere, 0.5 sn süreklilik filtresi (*debouncing*), anlık zaman damgalı Komut Penceresi bildirimleri ve kritik epilepsi tespitinde sesli uyarı.
- **Donanımsız Test + Gerçek CSV Desteği:** EEG donanımı olmadan 30 saniyelik 6 senaryolu sentetik EEG ile çalışır; ayrıca PhysioNet / Kaggle `.csv` kayıtlarıyla doğrudan kullanılabilir.

---

## Tanınan Nörolojik Örüntüler ve Uyarı Seviyeleri

| Kod | Durum | Kullanılan EEG Biyobelirteci | Uyarı Seviyesi |
|---:|---|---|---|
| `0` | **Normal (Sağlıklı Dinlenme)** | Baskın Alpha (8–13 Hz), dengeli genlik | `0` — Normal |
| `1` | **Epilepsi Nöbeti** | Yüksek genlik + 3 Hz diken-dalga (*spike-and-wave*) + yüksek Hat Uzunluğu | `2` — **KRİTİK** (+ sesli uyarı) |
| `2` | **Alzheimer / Demans Eğilimi** | Yaygın yavaşlama (*diffuse slowing*): yüksek `(Delta+Theta)/(Alpha+Beta)` oranı | `1` — Uyarı |
| `3` | **Parkinson Örüntüsü** | Aşırı Beta (13–30 Hz) senkronizasyonu | `1` — Uyarı |
| `4` | **DEHB / ADHD Örüntüsü** | Yüksek Theta/Beta oranı (TBR) | `1` — Uyarı |
| `5` | **Uyku Bozukluğu / İnsomnia** | Yüksek Gamma + Beta aşırı uyarılması (*hyperarousal*) | `1` — Uyarı |

---

## Simulink Model Mimarisi

```text
Ham EEG (From Workspace)
   │
   ▼
[On_Isleme]  ── 50 Hz Notch Filtre + 0.5–45 Hz Bant Geçiren Filtre
   │
   ├──► [Bant_Sinus_Sentezi] (Yol A: 5 Bant Sinüs Sentezi)
   │       └── Delta, Theta, Alpha, Beta, Gamma saf sinüsleri + Toplam sentez
   │
   ├──► [ZOH 256 Hz] ──► [Baskin_Frekans_Sinus] (Yol B: Kayar Pencereli FFT)
   │                       └── Faz-sürekli tekil saf sinüs, f_dom(t), A_dom(t)
   │
   └──► [ZOH 256 Hz] ──► [Norolojik_Tani_ve_Uyari] (Yol C: 6 Sınıflı Tanı & Uyarı)
                           ├── 2 sn kayar pencere (FFT bant güçleri + RMS + Line Length + TBR)
                           ├── 0.5 sn süreklilik filtresi (yanlış alarmları azaltır)
                           └── Çıkışlar: Hastalık Kodu, Uyarı Seviyesi, Güven Skoru, Anlık Uyarı
```

---

## Kurulum ve Çalıştırma

1. Depoyu indirin veya klonlayın:
   ```bash
   git clone https://github.com/erenaltas/eeg-to-sine-neuro-simulink.git
   ```
2. MATLAB'ı açın ve proje klasörüne geçin:
   ```matlab
   cd('eeg-to-sine-neuro-simulink')
   run_project
   ```
3. `run_project` çalıştığında:
   - `eeg_to_sine.slx` modeli otomatik oluşturulup çalıştırılır,
   - Anlık nörolojik uyarılar ve sınıflandırma doğruluğu Komut Penceresi'ne yazdırılır,
   - 2 analiz grafiği açılır ve `docs/` klasörüne yüksek çözünürlüklü PNG olarak kaydedilir.

### Kendi EEG Verinizle Test Etme
PhysioNet (*CHB-MIT*, *Sleep-EDF*) veya Kaggle'dan aldığınız `.csv` dosyasını kullanmak için `run_project.m` içinde şu satırı güncelleyin:
```matlab
csv_file = 'kendi_eeg_verim.csv';
```

---

## Çıktılar

`run_project` çalıştırıldığında 2 analiz penceresi açılır ve aşağıdaki görseller otomatik olarak `docs/` klasörüne kaydedilir:
- `docs/simulink_model.png` — Simulink model blok şeması
- `docs/eeg_to_sine_output.png` — Ham/Temiz EEG, 5 bant sinüs dalgaları ve baskın frekans saf sinüs çıktıları
- `docs/neuro_alert_panel.png` — 6 sınıflı nörolojik örüntü sınıflandırma, uyarı seviyesi, güven skoru ve bant güç dağılımı

---

## Dosya Yapısı

```text
eeg-to-sine-neuro-simulink/
├── run_project.m               # Ana calistirma, analiz ve gorsel disa aktarma betigi
├── build_eeg_to_sine_model.m   # Simulink modelini (.slx) programatik kuran betik
├── generate_sample_eeg.m       # 6 senaryolu sentetik EEG ureteci + CSV okuyucu
├── docs/                       # Otomatik uretilen model ve grafik ekran goruntuleri
├── .gitignore
├── LICENSE
└── README.md
```

## Yazar

- **erenaltas** — [github.com/erenaltas](https://github.com/erenaltas)

## Lisans

Bu proje [MIT Lisansı](LICENSE) ile lisanslanmıştır.
