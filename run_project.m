%% EEG -> Sinus Dalgasi & Coklu Norolojik Hastalik Tani/Uyari Simulink Projesi
% NOT: Bu sistem yalnizca egitim, arastirma ve prototip amaclidir;
%      tibbi tani veya klinik karar destek sistemi olarak kullanilamaz.

clear; clc; close all;

%% 1. Parametreler ve EEG Verisi
fs = 256;            % Ornekleme frekansi (Hz)
duration = 30;       % 6 farkli norolojik senaryo x 5 sn = 30 sn
csv_file = '';       % Kendi veriniz icin ornek: 'kendi_eeg_verim.csv'
sesli_uyari = true;  % Kritik epilepsi uyarisinda sesli bip cal
export_docs = true;  % GitHub README icin docs/ klasorune PNG gorselleri kaydet

fprintf('[1/4] Coklu norolojik senaryo EEG verisi hazirlaniyor...\n');
[eeg_input, meta] = generate_sample_eeg(duration, fs, csv_file);
assignin('base', 'eeg_input', eeg_input);

%% 2. Simulink Modelini Olustur
fprintf('[2/4] Simulink modeli olusturuluyor (eeg_to_sine.slx)...\n');
modelName = build_eeg_to_sine_model('eeg_to_sine', fs);
set_param(modelName, 'StopTime', num2str(meta.duration));

%% 3. Simulasyonu Calistir (Anlik uyarilar Komut Penceresine akar)
fprintf('\n[3/4] Simulasyon calistiriliyor — Anlik Norolojik Uyari Akisi:\n');
fprintf('--------------------------------------------------------------------------\n');
simOut = sim(modelName, 'ReturnWorkspaceOutputs', 'on');
fprintf('--------------------------------------------------------------------------\n');

% Cikis verilerini al
t_sim       = simOut.get('out_clean_eeg').time;
clean_eeg   = simOut.get('out_clean_eeg').signals.values;
band_sines  = simOut.get('out_band_sines').signals.values;
synth_sine  = simOut.get('out_synth_sine').signals.values;
dom_sine    = simOut.get('out_dom_sine').signals.values;
dom_freq    = simOut.get('out_dom_freq').signals.values;
dom_amp     = simOut.get('out_dom_amp').signals.values;

disease_id  = simOut.get('out_disease_id').signals.values;
alert_level = simOut.get('out_alert_level').signals.values;
confidence  = simOut.get('out_confidence').signals.values;
band_powers = simOut.get('out_band_powers').signals.values;

% Sentetik testte siniflandirma dogrulugunu hesapla (pencere gecis suresi haric)
if strcmp(meta.source, 'synthetic_neuro_suite')
    true_interp = interp1(meta.t, meta.true_labels, t_sim, 'nearest', 'extrap');
    seg = meta.duration / 6;
    % Her 5 sn'lik bolumun ilk 2 saniyesi (kayar pencere gecisi) haric degerlendir
    eval_mask = mod(t_sim, seg) >= 2.0 & t_sim <= (meta.duration - 0.1);
    acc = 100 * mean(disease_id(eval_mask) == true_interp(eval_mask));
    fprintf('Kararli Bolge Siniflandirma Dogrulugu: %.1f%%\n', acc);
end

% Kritik (seviye 2) uyari tetiklendiyse kisa sesli uyari
if sesli_uyari && any(alert_level == 2)
    try
        t_beep = (0:1/8000:0.25);
        sound(0.4 * sin(2*pi*880*t_beep), 8000);
    catch
        beep;
    end
end

%% 4. Gorsellestirme — Grafik 1: EEG -> Sinus Dalgasi Donusumu
fprintf('[4/4] Analiz ve uyari grafikleri ciziliyor...\n');

fig1 = figure('Name', '1. EEG -> Sinus Dalgasi Donusumu', ...
              'Color', 'w', 'Position', [50, 60, 1260, 780]);

subplot(4, 1, 1);
plot(eeg_input(:,1), eeg_input(:,2), 'Color', [0.78 0.78 0.78], 'LineWidth', 0.7); hold on;
plot(t_sim, clean_eeg, 'Color', [0.05 0.35 0.75], 'LineWidth', 1.0);
grid on;
title('1. Ham EEG Sinyali vs On Islemeli Temiz EEG (0.5-45 Hz)');
ylabel('Genlik (\muV)');
legend('Ham EEG', 'Temizlenmis EEG', 'Location', 'northeast');
xlim([0 meta.duration]);

subplot(4, 1, 2);
bandNames = {'Delta (2 Hz)', 'Theta (6 Hz)', 'Alpha (10.5 Hz)', 'Beta (20 Hz)', 'Gamma (37.5 Hz)'};
colors = [0.20 0.45 0.85; 0.10 0.65 0.45; 0.90 0.55 0.10; 0.80 0.20 0.25; 0.55 0.25 0.75];
offsets = [120, 60, 0, -60, -120];
hold on;
for k = 1:5
    plot(t_sim, band_sines(:, k) + offsets(k), 'Color', colors(k, :), 'LineWidth', 0.9);
end
grid on;
yticks(fliplr(offsets));
yticklabels(fliplr(bandNames));
title('2. Yol A: 5 Beyin Dalgasi Bandinin Ayri Saf Sinus Dalgalari');
xlim([0 meta.duration]);

subplot(4, 1, 3);
plot(t_sim, synth_sine, 'Color', [0.10 0.55 0.45], 'LineWidth', 0.9); hold on;
plot(t_sim, dom_sine, 'Color', [0.85 0.20 0.20], 'LineWidth', 1.1);
grid on;
title('3. Cikis Sinus Dalgalari: 5-Bant Toplam Sentez vs Baskin Frekans Saf Sinus');
ylabel('Genlik (\muV)');
legend('5-Bant Sentez Sinus', 'Baskin Frekans Saf Sinus', 'Location', 'northeast');
xlim([0 meta.duration]);

subplot(4, 1, 4);
yyaxis left;
plot(t_sim, dom_freq, 'Color', [0.15 0.30 0.75], 'LineWidth', 1.4);
ylabel('Baskin Frekans (Hz)');
ylim([0 45]);
yyaxis right;
plot(t_sim, dom_amp, '--', 'Color', [0.85 0.40 0.10], 'LineWidth', 1.1);
ylabel('Baskin Genlik (\muV)');
grid on;
title('4. Yol B (FFT): Anlik Baskin Frekans f_{dom}(t) ve Genlik A_{dom}(t)');
xlabel('Zaman (saniye)');
xlim([0 meta.duration]);

%% 5. Gorsellestirme — Grafik 2: Norolojik Hastalik Tani ve Uyari Paneli
fig2 = figure('Name', '2. Norolojik Hastalik Tanima ve Uyari Paneli', ...
              'Color', 'w', 'Position', [100, 90, 1260, 760]);

subplot(3, 1, 1);
if strcmp(meta.source, 'synthetic_neuro_suite')
    stairs(meta.t, meta.true_labels, '--', 'Color', [0.45 0.45 0.45], 'LineWidth', 1.4); hold on;
end
stairs(t_sim, disease_id, 'Color', [0.82 0.15 0.15], 'LineWidth', 2.0);
grid on;
yticks(0:5);
yticklabels({'0: Normal', '1: Epilepsi', '2: Alzheimer', '3: Parkinson', '4: DEHB/ADHD', '5: Insomnia'});
ylim([-0.5 5.5]);
xlim([0 meta.duration]);
title('1. Norolojik Oruntu Siniflandirma (Gri Kesikli: Test Senaryosu | Kirmizi: Sistem Tespiti)');
if strcmp(meta.source, 'synthetic_neuro_suite')
    legend('Gercek Senaryo', 'Sistem Tespiti', 'Location', 'northwest');
end

subplot(3, 1, 2);
yyaxis left;
area(t_sim, alert_level, 'FaceColor', [0.95 0.25 0.20], 'FaceAlpha', 0.25, ...
     'EdgeColor', [0.85 0.10 0.10], 'LineWidth', 1.5);
yticks([0 1 2]);
yticklabels({'Normal (0)', 'Uyari (1)', 'KRITIK (2)'});
ylim([-0.2 2.4]);
ylabel('Uyari Seviyesi');

yyaxis right;
plot(t_sim, confidence, 'Color', [0.10 0.45 0.75], 'LineWidth', 1.4);
ylim([0 105]);
ylabel('Guven Skoru (%)');
grid on;
xlim([0 meta.duration]);
title('2. Gercek Zamanli Uyari Seviyesi ve Siniflandirma Guven Skoru');

subplot(3, 1, 3);
bp = squeeze(band_powers);
if size(bp, 1) == 5 && size(bp, 2) == numel(t_sim)
    bp = bp';
end
hArea = area(t_sim, bp * 100, 'LineWidth', 0.6);
for k = 1:5
    hArea(k).FaceColor = colors(k, :);
end
grid on;
ylim([0 100]);
xlim([0 meta.duration]);
ylabel('Bagil Guc (%)');
xlabel('Zaman (saniye)');
title('3. Tani Icin Kullanilan 5 Beyin Dalgasi Bandinin Anlik Bagil Guc Dagilimi');
legend('Delta', 'Theta', 'Alpha', 'Beta', 'Gamma', 'Location', 'eastoutside');

%% 6. GitHub README icin Gorselleri Otomatik Kaydet (docs/)
if export_docs
    if ~isfolder('docs')
        mkdir('docs');
    end
    try
        print(['-s' modelName], '-dpng', '-r200', fullfile('docs', 'simulink_model.png'));
        saveas(fig1, fullfile('docs', 'eeg_to_sine_output.png'));
        saveas(fig2, fullfile('docs', 'neuro_alert_panel.png'));
        fprintf('Gorseller docs/ klasorune kaydedildi (GitHub README icin hazir).\n');
    catch ME
        fprintf('Uyari: Gorsel kaydetme atlandi (%s)\n', ME.message);
    end
end

fprintf('Tamamlandi! Simulink modelini ve iki analiz penceresini inceleyebilirsiniz.\n');
