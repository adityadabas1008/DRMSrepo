%% Delta-Sigma-Modulator 2. Ordnung (CIFB)
% DELSIG, Simulink und optionaler Ngspice-Vergleich
clc; clearvars; close all;

%% 1. Projektspezifikationen
L = 2;
form = 'CIFB';
fs = 1e6;
Ts = 1/fs;
BW = 1000;
OSR = fs/(2*BW);

N = 2^16;
cycles = 32;
fx = cycles*fs/N;
A = 0.5;                 % Normierte Amplitude

VDD = 1.5;
Vref = 1.5;                % DAC-Spannungshub: 0 bis 3 V
VCM = VDD/2;
VFS = Vref/2;            % Referenzamplitude: 1.5 V

Hinf = 1.5;
nlev = 2;
xlim_target = [0.8 0.8]; % Normierte Zustandsgrenzen zur Skalierung

Nexport = 2^14;
t_sample = 480e-9;       % Ngspice-Abtastzeitpunkt innerhalb eines Takts
phaseOffset = 491e-9;    % Bisherige Phase des Eingangssignals
exportPath = '\\wsl.localhost\Ubuntu\home\julia\Master\1.Semester\DRMSrepo';

% false: PWL-Eingang exportieren; danach in Xschem simulieren
% true:  vorhandene Ngspice-Daten vergleichen (kein neuer Export)
compareNgspice = true;

%% 2. NTF-Entwurf und Zustandsskalierung
H = synthesizeNTF(L,OSR,0,Hinf);
[a,g,b,c] = realizeNTF(H,form);
b(2:end) = 0;
ABCD = stuffABCD(a,g,b,c,form);
[ABCDs,~] = scaleABCD(ABCD,nlev,fx/fs,xlim_target);
[a,g,b,c] = mapABCD(ABCDs,form);

% Kapazitaeten aus Xschem
C1 = 27e-12;
C2 = 4.7e-12;
C3 = 30e-12;
C4 = 6e-12;
C6 = 3.7e-12;

a1_val = C2/C1;
b1_val = C2/C1;
a2_val = C6/C3;
c1_val = C4/C3;
c2_val = c(2);           % Positiver Quantisierereingangs-Gain

ABCDs = [1       0       b1_val  -a1_val;
         c1_val  1       0       -a2_val;
         0       c2_val  0        0];

fprintf('\n=== Entwurf ===\n');
fprintf('OSR = %.0f | fx = %.5f Hz\n',OSR,fx);
fprintf('a1 = %.10g | a2 = %.10g | b1 = %.10g\n',a1_val,a2_val,b1_val);
fprintf('c1 = %.10g | c2 = %.10g\n',c1_val,c2_val);
fprintf('Vref = %.2f V | VCM = %.2f V | Eingangsamplitude = %.2f V\n', ...
    Vref,VCM,VFS*A);

%% 3. Eingangssignal und Ngspice-Export

t = (0:N-1)'*Ts;
u = A*sin(2*pi*fx*(t+phaseOffset));

if ~compareNgspice

    u_spice = VCM + VFS*u;

    Ts_ns = 1000;
    trise_ns = 1;

    fid = fopen(fullfile(exportPath,'DSM_input.inc'),'w');
    assert(fid ~= -1,'Datei konnte nicht geoeffnet werden.');

    fprintf(fid,'VINPUT vin 0 PWL(\n');

    fprintf(fid,'+ 0 %.12g\n',u_spice(1));

    for k = 2:Nexport

        tk_ns = (k-1)*Ts_ns;

        fprintf(fid,'+ %dn %.12g\n', ...
            tk_ns,u_spice(k-1));

        fprintf(fid,'+ %dn %.12g\n', ...
            tk_ns+trise_ns,u_spice(k));

    end

    fprintf(fid,'+ %dn %.12g\n', ...
        Nexport*Ts_ns,u_spice(Nexport));

    fprintf(fid,'+ )\n');

    fclose(fid);

    fprintf('Ngspice: %d Samples exportiert.\n',Nexport);

end
%% 4. DELSIG-Simulation
v_ref = simulateDSM(u.',ABCDs,nlev);
v_ref = v_ref(:);
Rref = measureDSM(v_ref,fs,BW,cycles);

%% 5. Simulink-Simulation
simIn = Simulink.SimulationInput('dsm_l2_sim');
simIn = simIn.setVariable('Ts',Ts);
simIn = simIn.setVariable('a1_val',a1_val);
simIn = simIn.setVariable('a2_val',a2_val);
simIn = simIn.setVariable('b1_val',b1_val);
simIn = simIn.setVariable('c1_val',c1_val);
simIn = simIn.setVariable('c2_val',c2_val);

sig.time = t;
sig.signals.values = u;
sig.signals.dimensions = 1;
simIn = simIn.setExternalInput(sig);
simIn = simIn.setModelParameter( ...
    'SolverType','Fixed-step', ...
    'Solver','FixedStepDiscrete', ...
    'FixedStep',num2str(Ts,17), ...
    'StartTime','0', ...
    'StopTime',num2str(t(end),17), ...
    'SaveOutput','on', ...
    'OutputSaveName','yout', ...
    'SaveFormat','Dataset');

out = sim(simIn);

y1sim = out.yout.get('y1').Values.Data;
y2sim = out.yout.get('y2').Values.Data;
vsim  = out.yout.get('v').Values.Data;
y1sim = y1sim(:);
y2sim = y2sim(:);
vsim = vsim(:);
assert(all([numel(y1sim),numel(y2sim),numel(vsim)]==N), ...
    'Falsche Sample-Anzahl.');
Rsim = measureDSM(vsim,fs,BW,cycles);

%% 6. Theoretisches SQNR des normierten Modells
AA = ABCDs(1:2,1:2);
Bu = ABCDs(1:2,3);
Bv = ABCDs(1:2,4);
CC = ABCDs(3,1:2);
Acl = AA+Bv*CC;
fb = linspace(0,BW,4097);
ntfb = arrayfun(@(f) ...
    1+CC*((exp(2i*pi*f/fs)*eye(2)-Acl)\Bv),fb);
stfx = CC*((exp(2i*pi*fx/fs)*eye(2)-Acl)\Bu);
Delta = 2; % Normierte DAC-Schrittweite
Pq = (Delta^2/12)*(2/fs)*trapz(fb,abs(ntfb).^2);
SQNRtheory = 10*log10((A^2/2)*abs(stfx)^2/Pq);

%% 7. Ergebnisse und Frequenzbereich
fprintf('\n=== Ergebnisse ===\n');
fprintf('Theoretisches SQNR: %.2f dB\n',SQNRtheory);
fprintf('DELSIG:   SNR = %.2f dB | SNDR = %.2f dB\n',Rref.SNR,Rref.SNDR);
fprintf('Simulink: SNR = %.2f dB | SNDR = %.2f dB\n',Rsim.SNR,Rsim.SNDR);
fprintf('DELSIG/Simulink: identische Bits = %.2f %%\n',100*mean(vsim==v_ref));

figure('Name','DSM Spektrum');
semilogx(Rref.f(2:end),Rref.dBFS(2:end),'k'); hold on;
semilogx(Rsim.f(2:end),Rsim.dBFS(2:end),'b--');
xline(BW,'r--','Bandbreite','HandleVisibility','off');
xline(fx,'g--','Testton','HandleVisibility','off');
legend('DELSIG','Simulink');
xlabel('Frequenz [Hz]'); ylabel('Leistung [dBFS/bin]');
xlim([fs/N fs/2]); ylim([-190 10]); grid on;

%% 8. Normierte Signale im Zeitbereich
figure('Name','DSM Zeitbereich (normiert)');
subplot(3,1,1);
plot(t*1e6,u,'r'); ylabel('u (norm.)'); xlim([0 4100]); grid on;
subplot(3,1,2);
stairs(t*1e6,y1sim,'g'); hold on;
stairs(t*1e6,y2sim,'m');
legend('y1','y2'); ylabel('Zustand (norm.)'); xlim([400 500]); grid on;
subplot(3,1,3);
stairs(t*1e6,vsim,'b'); ylabel('v (norm.)'); xlabel('Zeit [us]');
xlim([400 500]); ylim([-1.2 1.2]); grid on;

%% 9. Ngspice-Spektralanalyse

if compareNgspice

    filename = fullfile(exportPath,'DSM_ngspice_phy.txt');
    data = readmatrix(filename,'NumHeaderLines',1);

    fprintf('\n=== Importkontrolle ===\n');
    fprintf('Samples: %d / %d\n',size(data,1),Nexport);
    fprintf('Spalten: %d\n',size(data,2));

    assert(size(data,2)==3, ...
        'Erwartet werden Zeit und Ausgangsspannung.');

    assert(size(data,1)==Nexport, ...
        'Falsche Anzahl an Ngspice-Samples.');

    assert(all(isfinite(data(:))), ...
        'Ungueltige Ngspice-Daten.');

    M = Nexport;

    %% Zeitraster und Normierung

    t_cmp = data(:,1)-t_sample;
    u_cmp = (data(:,2)-VCM)/VFS;
    v_cmp = (data(:,3)-VCM)/VFS;

    du = u_cmp-u(1:M);
    k_err = find(abs(du)>1e-7,1,'first');

    fprintf('Max. Eingangsdifferenz: %.9e V\n', ...
        VFS*max(abs(du)));

    if ~isempty(k_err)
        fprintf('Erste Abweichung: Sample %d\n',k_err);
        fprintf('Zeitpunkt: %.6f ms\n',t_cmp(k_err)*1e3);
        fprintf('MATLAB:  %.9f V\n',VCM+VFS*u(k_err));
        fprintf('Ngspice: %.9f V\n',data(k_err,2));
    end

    figure('Name','Eingangssignal-Kontrolle');
    plot(t_cmp*1e3,u(1:M),'b');
    hold on;
    plot(t_cmp*1e3,u_cmp,'r--');
    legend('MATLAB','Ngspice');
    xlabel('Zeit [ms]');
    ylabel('Normierte Amplitude');
    grid on;

    assert(max(abs(u_cmp-u(1:M)))<1e-7, ...
        'Eingangssignale stimmen nicht ueberein.');

    assert(max(abs(t_cmp-t(1:M)))<1e-10, ...
        'Ungueltiges Zeitraster.');

    assert(max(abs(abs(v_cmp)-1))<1e-5, ...
        'Ungueltige DAC-Ausgangsspannung.');

    % Physikalische DAC-Spannung in Bitstream umwandeln
    v_spice_bits = 2*(v_cmp>0)-1;

    %% Parameter der Spektralanalyse

    cycles_spice = round(fx*M/fs);

    assert(abs(cycles_spice-fx*M/fs)<1e-9, ...
        'Keine kohaerente Abtastung.');

    fprintf('\n=== FFT-Parameter ===\n');
    fprintf('Samples: %d\n',M);
    fprintf('Signalperioden: %d\n',cycles_spice);
    fprintf('Frequenzaufloesung: %.4f Hz\n',fs/M);
    fprintf('Simulationsdauer: %.3f ms\n',M/fs*1e3);

    %% SNR und SNDR

    Rspice = measureDSM( ...
        v_spice_bits,fs,BW,cycles_spice);

    Rsim_cmp = measureDSM( ...
        vsim(1:M),fs,BW,cycles_spice);

    Rref_cmp = measureDSM( ...
        v_ref(1:M),fs,BW,cycles_spice);

    fprintf('\n=== Spektralanalyse ===\n');

    fprintf('DELSIG:   SNR = %.2f dB | SNDR = %.2f dB\n', ...
        Rref_cmp.SNR,Rref_cmp.SNDR);

    fprintf('Simulink: SNR = %.2f dB | SNDR = %.2f dB\n', ...
        Rsim_cmp.SNR,Rsim_cmp.SNDR);

    fprintf('Ngspice:  SNR = %.2f dB | SNDR = %.2f dB\n', ...
        Rspice.SNR,Rspice.SNDR);

    fprintf('SNDR-Abweichung: %.2f dB\n', ...
        Rspice.SNDR-Rsim_cmp.SNDR);

    %% BER als zusaetzliche Information

    valid = t_cmp>=100e-6;

    BER = 100*mean( ...
        v_spice_bits(valid)~=vsim(valid));

    fprintf('BER: %.2f %%\n',BER);

    %% Gesamtes Frequenzspektrum

    figure('Name','DSM Spektralvergleich');

    semilogx(Rref_cmp.f(2:end), ...
        Rref_cmp.dBFS(2:end),'k');
    hold on;

    semilogx(Rsim_cmp.f(2:end), ...
        Rsim_cmp.dBFS(2:end),'b--');

    semilogx(Rspice.f(2:end), ...
        Rspice.dBFS(2:end),'r');

    xline(BW,'k--','Bandbreite', ...
        'HandleVisibility','off');

    xline(fx,'g--','Testton', ...
        'HandleVisibility','off');

    xlabel('Frequenz [Hz]');
    ylabel('Leistung [dBFS/bin]');
    legend('DELSIG','Simulink','Ngspice');

    xlim([fs/M fs/2]);
    ylim([-190 10]);
    grid on;

    %% Detailansicht des Nutzbands

    figure('Name','DSM Nutzband');

    plot(Rref_cmp.f,Rref_cmp.dBFS,'k.-');
    hold on;

    plot(Rsim_cmp.f,Rsim_cmp.dBFS,'b--');

    plot(Rspice.f,Rspice.dBFS,'r.-');

    xline(BW,'k--','Bandbreite', ...
        'HandleVisibility','off');

    xline(fx,'g--','Testton', ...
        'HandleVisibility','off');

    xline(2*fx,'m--','2. Harmonische', ...
        'HandleVisibility','off');

    xlabel('Frequenz [Hz]');
    ylabel('Leistung [dBFS/bin]');
    legend('DELSIG','Simulink','Ngspice');

    xlim([0 1.2*BW]);
    ylim([-190 10]);
    grid on;

end

%% Tiefpassgefilterter Bitstream zur Funktionskontrolle

Navg = 128;

u_lp = movmean(u(1:M),Navg);
v_sim_lp = movmean(vsim(1:M),Navg);
v_spice_lp = movmean(v_spice_bits,Navg);

figure('Name','Rekonstruiertes Eingangssignal');

plot(t_cmp*1e3,u_lp,'k','LineWidth',1.5);
hold on;

plot(t_cmp*1e3,v_sim_lp,'b--');
plot(t_cmp*1e3,v_spice_lp,'r');

xlabel('Zeit [ms]');
ylabel('Normierte Amplitude');

legend('Eingangssignal','Simulink','Ngspice');
grid on;

%% Amplitudenkontrolle pro Signalperiode

Ns_period = round(fs/fx);

fprintf('\n=== Periodenanalyse ===\n');

for k = 1:cycles_spice

    idx = (k-1)*Ns_period + (1:Ns_period);

    basis = exp(-2i*pi*fx*t(idx));

    A_sim = 2*abs(mean(vsim(idx).*basis));

    A_spice = 2*abs(mean(v_spice_bits(idx).*basis));

    fprintf('Periode %d: Simulink = %.5f | Ngspice = %.5f\n', ...
        k,A_sim,A_spice);

end

%% Bestimmung der Noise-Shaping-Steigung

edges = logspace(log10(2000),log10(20000),21);

f_fit = zeros(numel(edges)-1,1);
P_fit = zeros(numel(edges)-1,1);

for k = 1:numel(edges)-1

    idx = Rspice.f>=edges(k) & ...
        Rspice.f<edges(k+1);

    f_fit(k) = sqrt(edges(k)*edges(k+1));

    % Mittelwert der linearen Rauschleistung
    P_fit(k) = 10*log10( ...
        mean(10.^(Rspice.dBFS(idx)/10)));

end

p = polyfit(log10(f_fit),P_fit,1);

fprintf('Noise-Shaping-Steigung: %.2f dB/Dekade\n',p(1));

%% 10. Amplitude-Sweep-Analyse

% Kleine Amplituden logarithmisch,
% grosse Amplituden mit feinerer Aufloesung

A_sweep = [ ...
    10.^((-60:5:-10)/20), ...
    0.4, 0.5, 0.6, 0.65, 0.7, ...
    0.75, 0.8, 0.85, 0.9, ...
    0.925, 0.95, 0.975, 1.0];

A_dBFS = 20*log10(A_sweep);

SNR_sweep = zeros(size(A_sweep));
SNDR_sweep = zeros(size(A_sweep));

Xmax_sweep = zeros(numel(A_sweep),2);

fprintf('\n=== Amplitude Sweep ===\n');

for k = 1:numel(A_sweep)

    % Eingangssignal mit variabler Amplitude
    u_test = A_sweep(k)*sin(2*pi*fx*(t+phaseOffset));

    % Simulation mit unveraenderten Koeffizienten
    [v_test,x_test] = simulateDSM( ...
        u_test.',ABCDs,nlev);

    v_test = v_test(:);

    % Spektralanalyse
    R_test = measureDSM(v_test,fs,BW,cycles);

    SNR_sweep(k) = R_test.SNR;
    SNDR_sweep(k) = R_test.SNDR;

    % Maximale normierte Integratorzustaende
    Xmax_sweep(k,:) = max(abs(x_test),[],2).';

    fprintf(['A = %.4f | %7.2f dBFS | ' ...
             'SNR = %7.2f dB | SNDR = %7.2f dB | ' ...
             'y1 = %.4f V | y2 = %.4f V\n'], ...
             A_sweep(k), ...
             A_dBFS(k), ...
             SNR_sweep(k), ...
             SNDR_sweep(k), ...
             VFS*Xmax_sweep(k,1), ...
             VFS*Xmax_sweep(k,2));

end

%% SNR und SNDR ueber Eingangsamplitude

figure('Name','DSM Amplitude Sweep');

plot(A_dBFS,SNR_sweep,'b-o');
hold on;

plot(A_dBFS,SNDR_sweep,'r-s');

yline(100,'k--','Projektziel');
xline(20*log10(A),'g--','Arbeitspunkt');

xlabel('Eingangsamplitude [dBFS]');
ylabel('SNR / SNDR [dB]');

legend('SNR','SNDR','Location','best');
grid on;

%% Maximale Integratoraussteuerung

figure('Name','Integrator-Aussteuerung');

semilogy(A_dBFS,VFS*Xmax_sweep(:,1),'b-o');
hold on;

semilogy(A_dBFS,VFS*Xmax_sweep(:,2),'r-s');

yline(VFS*xlim_target(1),'g--','Entwurfsgrenze');
yline(VCM,'k--','Ideale Versorgungsgrenze');

xlabel('Eingangsamplitude [dBFS]');
ylabel('Max. |y - VCM| [V]');

legend('Integrator 1','Integrator 2','Location','best');
grid on;

%% Signal und Noise Transfer Function

f_tf = logspace(1,log10(fs/2),4096);

STF = arrayfun(@(f) ...
    CC*((exp(2i*pi*f/fs)*eye(2)-Acl)\Bu),f_tf);

NTF = arrayfun(@(f) ...
    1+CC*((exp(2i*pi*f/fs)*eye(2)-Acl)\Bv),f_tf);

figure('Name','STF und NTF');

semilogx(f_tf,20*log10(abs(STF)), ...
    'b','LineWidth',1.5);
hold on;

semilogx(f_tf,20*log10(abs(NTF)), ...
    'r','LineWidth',1.5);

xline(BW,'g--','Bandbreite', ...
    'HandleVisibility','off');

xline(fx,'m--','Testton', ...
    'HandleVisibility','off');

yline(0,'k:','0 dB', ...
    'HandleVisibility','off');

xlabel('Frequenz [Hz]');
ylabel('Verstaerkung [dB]');

legend('STF','NTF','Location','best');
xlim([10 fs/2]);
ylim([-160 10]);
grid on;

%% Ergebnistabelle

resultsSweep = table( ...
    A_sweep.', ...
    A_dBFS.', ...
    VFS*A_sweep.', ...
    SNR_sweep.', ...
    SNDR_sweep.', ...
    VFS*Xmax_sweep(:,1), ...
    VFS*Xmax_sweep(:,2), ...
    'VariableNames',{'A_norm','A_dBFS','A_V', ...
    'SNR_dB','SNDR_dB','Y1max_V','Y2max_V'});

disp(resultsSweep);

% %% 9. Optionaler Ngspice-Vergleich
% if compareNgspice
%     filename = fullfile(exportPath,'DSM_ngspice.txt');
%     data = readmatrix(filename,'NumHeaderLines',1);
%     assert(size(data,2)==5 && size(data,1)>=Nexport, ...
%         'Zu wenige Samples oder ungueltiges Ngspice-Dateiformat.');
%     M = Nexport;
%     data = data(1:M,:);
%     assert(all(isfinite(data(:))),'Ungueltige Ngspice-Daten.');
% 
%     % Umrechnung von absoluten Spannungen in normierte Modellwerte
%     t_cmp  = data(:,1)-t_sample;
%     u_cmp  = (data(:,2)-VCM)/VFS;
%     y1_cmp = (data(:,3)-VCM)/VFS;
%     y2_cmp = (data(:,4)-VCM)/VFS;
%     v_cmp  = (data(:,5)-VCM)/VFS;
% 
%     assert(max(abs(t_cmp-t(1:M)))<1e-10,'Ungueltiges Zeitraster.');
%     assert(max(abs(u_cmp-u(1:M)))<1e-7, ...
%         'Eingangssignale stimmen nicht ueberein. Bitte neu exportieren und simulieren.');
%     assert(max(abs(abs(v_cmp)-1))<1e-5, ...
%         'DAC-Ausgang muss bei der Abtastung 0 V oder 3 V sein.');
% 
%     v_cmp_ref = vsim(1:M);
%     v_spice_bits = 2*(v_cmp>0)-1;
%     valid = t_cmp>=100e-6;
%     mismatch = v_spice_bits~=v_cmp_ref;
%     BER = 100*mean(mismatch(valid));
%     k = find(mismatch,1,'first');
% 
%     % Ideale Differenzengleichungen, Fehler anschliessend in Volt
%     e1 = diff(y1_cmp)-b1_val*u_cmp(1:end-1)+a1_val*v_cmp(1:end-1);
%     e2 = diff(y2_cmp)-c1_val*y1_cmp(1:end-1)+a2_val*v_cmp(1:end-1);
% 
%     fprintf('\n=== Ngspice ===\n');
%     fprintf('Samples: %d\n',M);
%     fprintf('Identische Bits (ab 100 us): %.2f %% | BER: %.2f %%\n',100-BER,BER);
%     fprintf('Max. |y1-VCM|: %.4f V\n',VFS*max(abs(y1_cmp)));
%     fprintf('Max. |y2-VCM|: %.4f V\n',VFS*max(abs(y2_cmp)));
%     fprintf('RMS-Integrationsfehler y1: %.3e V\n',VFS*sqrt(mean(e1.^2)));
%     fprintf('RMS-Integrationsfehler y2: %.3e V\n',VFS*sqrt(mean(e2.^2)));
%     if ~isempty(k)
%         fprintf('Erstes abweichendes Bit: Sample %d\n',k);
%     end
% 
%     % Beide Kurven in absoluten physikalischen Spannungen darstellen
%     refData = VCM+VFS*[u(1:M),y1sim(1:M),y2sim(1:M),v_cmp_ref];
%     spiceData = data(:,2:5);
%     labels = {'u [V]','y1 [V]','y2 [V]','v [V]'};
%     figure('Name','Simulink vs Ngspice');
%     for j = 1:4
%         subplot(4,1,j);
%         stairs(t_cmp*1e6,refData(:,j),'b'); hold on;
%         stairs(t_cmp*1e6,spiceData(:,j),'r--');
%         ylabel(labels{j}); xlim([400 500]); grid on;
%         if j==1, legend('Simulink','Ngspice'); end
%     end
%     xlabel('Zeit [us]');
% end
% 
% %% Lokale Funktion: SNR und SNDR


function R = measureDSM(v,fs,BW,cycles)
    v = v(:);
    N = numel(v);
    assert(mod(N,2)==0 && all(abs(abs(v)-1)<1e-9),'Ungueltiger Bitstream.');
    % Periodisches Hann-Fenster und einseitiges Leistungsspektrum
    w = 0.5-0.5*cos(2*pi*(0:N-1)'/N);
    V = fft(v.*w);
    P = abs(V(1:N/2+1)).^2/(N*sum(w.^2));
    P(2:end-1) = 2*P(2:end-1);
    f = (0:N/2)'*fs/N;

    band = f<=BW;
    sig = false(size(f));
    sig(cycles:cycles+2) = true;
    dc = false(size(f));
    dc(1:2) = true;
    residual = band & ~sig;
    noiseDist = residual & ~dc;
    noise = noiseDist;
    if 2*cycles*fs/N<=BW
        h2 = 2*cycles+1;
        noise(h2-1:h2+1) = false;
    end
    Ps = sum(P(sig));
    R.SNR = 10*log10(Ps/max(sum(P(noise)),realmin));
    R.SNDR = 10*log10(Ps/max(sum(P(noiseDist)),realmin));
    R.f = f;
    R.dBFS = 10*log10(max(P/0.5,realmin));
end
% 
% %% Analyse der tatsächlichen Integratorkoeffizienten
% 
% x1 = data(:,3) - VCM;
% x2 = data(:,4) - VCM;
% uin = data(:,2) - VCM;
% vfb = data(:,5) - VCM;
% 
% % Zustandsmodell des ersten Integrators
% X1 = [x1(1:end-1), uin(1:end-1), ...
%     vfb(1:end-1), ones(M-1,1)];
% 
% p1 = X1 \ x1(2:end);
% 
% % Zustandsmodell des zweiten Integrators
% X2 = [x2(1:end-1), x1(1:end-1), ...
%     vfb(1:end-1), ones(M-1,1)];
% 
% p2 = X2 \ x2(2:end);
% 
% fprintf('\n=== Koeffizientenanalyse ===\n');
% 
% fprintf('                  Ideal          Ngspice\n');
% fprintf('Int1 Zustand:     %.10f   %.10f\n',1,p1(1));
% fprintf('b1:               %.10f   %.10f\n',b1_val,p1(2));
% fprintf('a1:               %.10f   %.10f\n',a1_val,-p1(3));
% 
% fprintf('Int2 Zustand:     %.10f   %.10f\n',1,p2(1));
% fprintf('c1:               %.10f   %.10f\n',c1_val,p2(2));
% fprintf('a2:               %.10f   %.10f\n',a2_val,-p2(3));
% 
% fprintf('Offset Int1: %.3e V/Takt\n',p1(4));
% fprintf('Offset Int2: %.3e V/Takt\n',p2(4));
% 
% %% Spektralanalyse Ngspice
% 
% cycles_spice = round(fx*M/fs);
% 
% assert(abs(cycles_spice-fx*M/fs)<1e-9, ...
%     'Keine kohaerente Abtastung.');
% 
% Rspice = measureDSM(v_spice_bits,fs,BW,cycles_spice);
% Rsim_cmp = measureDSM(vsim(1:M),fs,BW,cycles_spice);
% Rref_cmp = measureDSM(v_ref(1:M),fs,BW,cycles_spice);
% 
% fprintf('\n=== Spektralanalyse ===\n');
% fprintf('DELSIG:   SNR = %.2f dB | SNDR = %.2f dB\n', ...
%     Rref_cmp.SNR,Rref_cmp.SNDR);
% fprintf('Simulink: SNR = %.2f dB | SNDR = %.2f dB\n', ...
%     Rsim_cmp.SNR,Rsim_cmp.SNDR);
% fprintf('Ngspice:  SNR = %.2f dB | SNDR = %.2f dB\n', ...
%     Rspice.SNR,Rspice.SNDR);
% 
% figure('Name','Spektralvergleich');
% 
% semilogx(Rref_cmp.f(2:end),Rref_cmp.dBFS(2:end),'k');
% hold on;
% 
% semilogx(Rsim_cmp.f(2:end),Rsim_cmp.dBFS(2:end),'b--');
% semilogx(Rspice.f(2:end),Rspice.dBFS(2:end),'r');
% 
% xline(BW,'k--','Bandbreite');
% xline(fx,'g--','Testton');
% 
% xlabel('Frequenz [Hz]');
% ylabel('Leistung [dBFS/bin]');
% legend('DELSIG','Simulink','Ngspice');
% xlim([fs/M fs/2]);
% ylim([-190 10]);
% grid on;