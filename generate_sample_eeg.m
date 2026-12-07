function [eeg_input, meta] = generate_sample_eeg(duration, fs, csv_path)
% GENERATE_SAMPLE_EEG Coklu norolojik durum iceren gercekci sentetik EEG uretir
% veya harici CSV dosyasindan gercek EEG verisi yukler.
%
% Senaryo (varsayilan 30 sn, 256 Hz):
%   0 -  5 sn : 0 = Normal (Saglikli Dinlenme - Alpha baskin)
%   5 - 10 sn : 1 = Epilepsi Nobeti (3 Hz diken-dalga / spike-and-wave, yuksek genlik)
%  10 - 15 sn : 2 = Alzheimer / Demans Oruntusu (Delta+Theta yaygin yavaslama)
%  15 - 20 sn : 3 = Parkinson Oruntusu (Asiri 20 Hz Beta senkronizasyonu)
%  20 - 25 sn : 4 = DEHB / ADHD Oruntusu (Yuksek Theta/Beta orani)
%  25 - 30 sn : 5 = Uyku Bozuklugu / Insomnia (Yuksek Beta+Gamma asiri uyarilma)
%
% Kullanim:
%   [eeg_input, meta] = generate_sample_eeg()
%   [eeg_input, meta] = generate_sample_eeg(30, 256)
%   [eeg_input, meta] = generate_sample_eeg([], 256, 'veri.csv')

    if nargin < 1 || isempty(duration)
        duration = 30; % saniye
    end
    if nargin < 2 || isempty(fs)
        fs = 256; % Hz
    end

    % Harici CSV dosyasi verildiyse onu yukle
    if nargin >= 3 && ~isempty(csv_path)
        if ~isfile(csv_path)
            error('CSV dosyasi bulunamadi: %s', csv_path);
        end
        raw = readmatrix(csv_path);
        if size(raw, 2) >= 2
            t = raw(:, 1);
            sig = raw(:, 2);
        else
            sig = raw(:, 1);
            t = (0:numel(sig)-1)' / fs;
        end
        sig = sig - mean(sig, 'omitnan');
        sig(isnan(sig)) = 0;
        eeg_input = [t(:), sig(:)];
        meta.fs = fs;
        meta.duration = t(end) - t(1);
        meta.t = t(:);
        meta.source = csv_path;
        meta.clean_ref = sig(:);
        meta.true_labels = zeros(size(t(:)));
        meta.class_names = get_class_names();
        return;
    end

    N = round(duration * fs);
    t = (0:N-1)' / fs;
    seg = duration / 6; % Her senaryo esit sureli (varsayilan 5 sn)

    % Yumusak gecisli senaryo pencereleri
    w0 = smooth_window(t, 0*seg, 1*seg, 0.25); % Normal
    w1 = smooth_window(t, 1*seg, 2*seg, 0.20); % Epilepsi Nobeti
    w2 = smooth_window(t, 2*seg, 3*seg, 0.25); % Alzheimer / Demans
    w3 = smooth_window(t, 3*seg, 4*seg, 0.25); % Parkinson
    w4 = smooth_window(t, 4*seg, 5*seg, 0.25); % DEHB / ADHD
    w5 = smooth_window(t, 5*seg, 6*seg, 0.25); % Uyku Bozuklugu / Insomnia

    % 0. Normal (Alpha ~ 10.5 Hz baskin, dengeli genlik)
    sig_normal = 32 * sin(2*pi*10.5*t + 0.3*sin(2*pi*0.3*t)) ...
               +  5 * sin(2*pi*2.0*t) ...
               +  5 * sin(2*pi*6.0*t) ...
               +  6 * sin(2*pi*19.0*t);

    % 1. Epilepsi Nobeti (3 Hz diken-dalga / spike-and-wave + yuksek genlik)
    %    Temel dalga (3 Hz) + harmonikler (6, 9, 12, 15 Hz) keskin diken olusturur
    phi_ep = 2*pi*3.0*t;
    spike_train = 85 * sin(phi_ep) ...
                + 45 * sin(2*phi_ep + 0.4) ...
                + 30 * sin(3*phi_ep + 0.8) ...
                + 22 * sin(4*phi_ep + 1.1) ...
                + 16 * sin(5*phi_ep + 1.4);
    sig_epilepsy = spike_train + 15 * sin(2*pi*18.0*t);

    % 2. Alzheimer / Demans (Yaygin yavaslama: Delta + Theta baskin, Alpha/Beta zayif)
    sig_alzheimer = 38 * sin(2*pi*2.0*t + 0.2*sin(2*pi*0.2*t)) ...
                  + 20 * sin(2*pi*5.2*t) ...
                  +  4 * sin(2*pi*10.0*t) ...
                  +  3 * sin(2*pi*18.0*t);

    % 3. Parkinson (Asiri Beta ~ 20 Hz senkronizasyonu)
    sig_parkinson = 34 * sin(2*pi*20.0*t + 0.25*sin(2*pi*0.4*t)) ...
                  + 12 * sin(2*pi*23.0*t) ...
                  +  7 * sin(2*pi*10.0*t) ...
                  +  4 * sin(2*pi*2.5*t);

    % 4. DEHB / ADHD (Yuksek Theta/Beta orani - 6 Hz Theta cok baskin)
    sig_adhd = 35 * sin(2*pi*6.0*t + 0.2*sin(2*pi*0.3*t)) ...
             +  8 * sin(2*pi*10.0*t) ...
             +  6 * sin(2*pi*2.2*t) ...
             +  3 * sin(2*pi*21.0*t);

    % 5. Uyku Bozuklugu / Insomnia (Yuksek Gamma + yuksek Beta asiri uyarilma)
    sig_insomnia = 28 * sin(2*pi*36.0*t) ...
                 + 18 * sin(2*pi*26.0*t) ...
                 +  5 * sin(2*pi*10.5*t) ...
                 +  4 * sin(2*pi*2.5*t);

    clean_eeg = w0 .* sig_normal ...
              + w1 .* sig_epilepsy ...
              + w2 .* sig_alzheimer ...
              + w3 .* sig_parkinson ...
              + w4 .* sig_adhd ...
              + w5 .* sig_insomnia;

    % Gercekci EEG gurultusu (beyaz + 1/f pembe + 50 Hz sebeke paraziti)
    rng(42);
    white_noise = 3.5 * randn(N, 1);
    W = fft(randn(N, 1));
    freqs = (0:N-1)' * (fs / N);
    freqs(freqs > fs/2) = fs - freqs(freqs > fs/2);
    pink_noise = real(ifft(W ./ sqrt(max(freqs, 0.5))));
    pink_noise = 4.0 * pink_noise / std(pink_noise);
    powerline_50hz = 12.0 * sin(2*pi*50*t + 0.7);

    raw_eeg = clean_eeg + pink_noise + white_noise + powerline_50hz;

    % Referans (gercek) sinif etiketleri (0..5)
    true_labels = min(5, floor(t / seg));

    eeg_input = [t, raw_eeg];

    meta.fs = fs;
    meta.duration = duration;
    meta.t = t;
    meta.source = 'synthetic_neuro_suite';
    meta.clean_ref = clean_eeg;
    meta.true_labels = true_labels;
    meta.class_names = get_class_names();
end

function names = get_class_names()
    names = { ...
        '0: Normal (Saglikli)', ...
        '1: Epilepsi Nobeti (KRITIK)', ...
        '2: Alzheimer / Demans Egilimi', ...
        '3: Parkinson (Beta Senkronizasyonu)', ...
        '4: DEHB / ADHD (Yuksek Theta/Beta)', ...
        '5: Uyku Bozuklugu / Insomnia' ...
    };
end

function w = smooth_window(t, t_start, t_end, rise)
    w_up   = 0.5 * (1 + tanh((t - t_start) / (rise / 2)));
    w_down = 0.5 * (1 - tanh((t - t_end)   / (rise / 2)));
    w = w_up .* w_down;
end
