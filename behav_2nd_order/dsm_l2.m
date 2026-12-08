%% Delta-Sigma-Modulator 2. Ordnung: Entwurf und Simulink-Verifikation
% Benoetigt: DELSIG Toolbox (Schreier) oder kompatible MATLAB-Funktionen.
% Simulink-Modell: dsm_l2_sim mit Gains b1_val, a1_val, a2_val,
% c1_val, c2_val. Outports: y1, y2, v. Beide Integratoren verzoegernd.
% Die 64-Sample-Darstellung dient NUR der Visualisierung.
clc; clearvars; close all;

%% 1. Projektspezifikationen
L = 2;                     % Modulatorordnung
form = 'CIFB';             % Cascade of Integrators with Feedback
fs = 1e6;                  % Modulatortakt [Hz]
Ts = 1/fs;                 % Abtastperiode [s]
BW = 1000;                 % Signalbandbreite [Hz]
OSR = fs/(2*BW);           % Oversampling Ratio = 500
N = 2^16;                  % FFT-Laenge; df = 15.26 Hz
cycles = 32;               % Ganzzahlige Perioden im FFT-Record
fx = cycles*fs/N;          % Kohaerenter Testton: 488.28125 Hz
A = 0.5;                   % Normierte Eingangs-Spitzenamplitude
Nwarm = 0;                 % Zwei Perioden als Einschwingphase
nlev = 2;                  % 1-Bit-Quantisierer: -1 und +1
SNR_target = 100;          % Projektziel [dB]

mdl = ['dsm_l2_sim'];
open_system(mdl);

% 'professor': NTF mit H_inf = 1.5; 'baseline': NTF (1-z^-1)^2
mode = 'professor';
Hinf = 1.5;                % Nur im Modus 'professor' verwendet
useScaling = true;         % Zustandsskalierung ein/aus
xlim_target = [0.8 0.8];   % Beispiel fuer normierte Zustandsgrenzen
runSimulink = true;        % false: nur Toolbox, ohne .slx testen
runVisual = true;          % Zusaetzliche 64-Sample-Darstellung
mdl = 'dsm_l2_sim';

assert(fx > 0 && fx < BW && BW < fs/2, 'Testton/Bandbreite ungueltig.');
required = {'synthesizeNTF','realizeNTF','stuffABCD','scaleABCD', ...
            'mapABCD','simulateDSM'};
for k = 1:numel(required)
    assert(exist(required{k},'file') ~= 0, ...
        ['DELSIG-Funktion fehlt: ' required{k}]);
end

%% 2. NTF-Entwurf und CIFB-Koeffizienten (nach Meiners)
switch mode
    case 'professor'
        % opt = 0: doppelte Nullstelle bei DC, daher g = 0.
        % Damit ist kein Resonator-Rueckkopplungspfad erforderlich.
        H = synthesizeNTF(L, OSR, 0, Hinf);
        [a,g,b,c] = realizeNTF(H, form);
        b(2:end) = 0;      % Eingang nur am ersten Summierer
        % Die Entfernung von b2/b3 aendert die STF, nicht die NTF.
    case 'baseline'
        % Identische unskalierte Architektur wie im bisherigen Modell.
        H = zpk([1 1],[0 0],1,Ts);
        Hinf = 4;
        a = [1 2]; g = 0; b = [1 0 0]; c = [1 1];
    otherwise
        error('mode muss professor oder baseline sein.');
end
ABCD = stuffABCD(a,g,b,c,form);

%% 3. Automatische Zustandsskalierung
% scaleABCD skaliert interne Zustaende durch eine Aehnlichkeitstransformation.
% Ideale STF/NTF bleiben erhalten. xlim_target ist KEINE Spannung in Volt.
% Stabilitaetsgrenze umax ist eine simulationsbasierte Schaetzung.
[ABCDs,umax] = scaleABCD(ABCD,nlev,fx/fs,xlim_target);
if useScaling
    ABCDuse = ABCDs;
else
    ABCDuse = ABCD;
end
[a,g,b,c] = mapABCD(ABCDuse,form);

% Die vorhandene CIFB-Topologie hat keinen g-Pfad und keine b2/b3-Pfade.
assert(all(abs(g(:)) < 1e-10) && all(abs(b(2:end)) < 1e-10), ...
       'Entwurf erfordert zusaetzliche Signalpfade im Simulink-Modell.');
a1_val = a(1);             % Negative DAC-Rueckkopplung zu Summierer 1
a2_val = a(2);             % Negative DAC-Rueckkopplung zu Summierer 2
b1_val = b(1);             % Eingangsgain vor Summierer 1
c1_val = c(1);             % Gain y1 -> Summierer 2
c2_val = c(2);             % Gain y2 -> Komparator

% Explizite Verifikation der Zuordnung zur vorhandenen Struktur:
% x1[n+1] = x1[n] + b1*u[n] - a1*v[n]
% x2[n+1] = x2[n] + c1*x1[n] - a2*v[n]
% yq[n]   = c2*x2[n]; v[n] = Q(yq[n])
ABCDmodel = [1 0 b1_val -a1_val; ...
             c1_val 1 0 -a2_val; ...
             0 c2_val 0 0];
assert(norm(ABCDmodel-ABCDuse,'fro') < 1e-9*max(1,norm(ABCDuse,'fro')), ...
       'ABCD passt nicht zur vorgesehenen Simulink-Topologie.');

fprintf('\n=== Entwurf ===\n');
fprintf('Modus: %s | Hinf = %.2f | OSR = %.1f\n',mode,Hinf,OSR);
fprintf('fx = %.5f Hz | BW = %.0f Hz | N = %d\n',fx,BW,N);
fprintf('a1 = %.10g | a2 = %.10g\n',a1_val,a2_val);
fprintf('b1 = %.10g | c1 = %.10g | c2 = %.10g\n',b1_val,c1_val,c2_val);
fprintf('Geschaetztes umax = %.4f | Eingang A = %.4f\n',umax,A);
if ~isfinite(umax) || A >= umax
    warning('Testamplitude liegt an/ueber geschaetzter Stabilitaetsgrenze.');
end

%% 4. Referenzsimulation mit der DELSIG-Toolbox
% Beide Simulatoren erhalten dasselbe Eingangssignal inkl. Einschwingphase.
Ntotal = N + Nwarm;
t = (0:Ntotal-1)'*Ts;
u = A*sin(2*pi*fx*t);
[v_ref,x_ref,~,~] = simulateDSM(u.',ABCDuse);
v_ref = v_ref(:);
assert(numel(v_ref)==Ntotal && size(x_ref,1)==2, ...
       'Unerwartetes Datenformat von simulateDSM.');
idx = Nwarm+(1:N);
Rref = measureDSM(v_ref(idx),fs,BW,cycles);
showResult('DELSIG',Rref,SNR_target);
fprintf('Max. |x1| = %.4f | Max. |x2| = %.4f\n', ...
    max(abs(x_ref(1,:))),max(abs(x_ref(2,:))));
if useScaling && any(max(abs(x_ref),[],2) > xlim_target(:))
    warning('DELSIG: Zielwerte der Zustandsskalierung ueberschritten.');
end

%% 5. Identische Simulation im eigenen Simulink-Modell
if runSimulink
    simIn = Simulink.SimulationInput(mdl);
    simIn = simIn.setVariable('Ts',Ts);
    simIn = simIn.setVariable('a1_val',a1_val);
    simIn = simIn.setVariable('a2_val',a2_val);
    simIn = simIn.setVariable('b1_val',b1_val);
    simIn = simIn.setVariable('c1_val',c1_val);
    simIn = simIn.setVariable('c2_val',c2_val);
    simIn = simIn.setModelParameter('SolverType','Fixed-step', ...
        'Solver','FixedStepDiscrete','FixedStep',num2str(Ts,17), ...
        'StartTime','0','SaveOutput','on','OutputSaveName','yout', ...
        'SaveFormat','Dataset');
    [y1sim,y2sim,vsim] = runModel(simIn,t,u);
    Rsim = measureDSM(vsim(idx),fs,BW,cycles);
    showResult('Simulink',Rsim,SNR_target);
    fprintf('Max. |y1| = %.4f | Max. |y2| = %.4f\n', ...
            max(abs(y1sim)),max(abs(y2sim)));
    if useScaling && any([max(abs(y1sim)),max(abs(y2sim))] > xlim_target)
        warning('Simulink: Zielwerte der Zustandsskalierung ueberschritten.');
    end
    fprintf('SNDR-Abweichung Simulink - DELSIG: %.2f dB\n',Rsim.SNDR-Rref.SNDR);
    fprintf('Identische Bits (gesamter Record): %.2f %%\n',100*mean(vsim==v_ref));
    % Nicht identische Bits sind bei unterschiedlicher Entscheidung bei 0
    % oder numerischen Rundungsfehlern moeglich; Spektren vergleichen.
else
    vsim = v_ref;
    % DELSIG liefert x[n+1], der Simulink-Outport x[n].
    x_aligned = [zeros(2,1), x_ref(:,1:end-1)];
    y1sim = x_aligned(1,:).'; y2sim = x_aligned(2,:).';
    Rsim = Rref;
end

%% 6. Theoretische SQNR-Abschaetzung fuer die TATSAECHLICHE NTF/STF
% Lineares Modell: v = C*x + e; x[n+1] = A*x + Bu*u + Bv*v.
% Weisses Quantisierungsrauschen mit Varianz Delta^2/12 (Naeherung).
% Die Formel 117.79 dB gilt nicht allgemein fuer Hinf = 1.5.
AA = ABCDuse(1:2,1:2); Bu = ABCDuse(1:2,3);
Bv = ABCDuse(1:2,4); CC = ABCDuse(3,1:2);
Acl = AA + Bv*CC;
fb = linspace(0,BW,4097);
ntfb = arrayfun(@(f) 1+CC*((exp(2i*pi*f/fs)*eye(2)-Acl)\Bv),fb);
stfx = CC*((exp(2i*pi*fx/fs)*eye(2)-Acl)\Bu);
Delta = 2;
Pq = (Delta^2/12)*(2/fs)*trapz(fb,abs(ntfb).^2);
SQNRtheory = 10*log10((A^2/2)*abs(stfx)^2/Pq);
fprintf('\nTheoretisches SQNR (weisses Rauschmodell): %.2f dB\n',SQNRtheory);

%% 7. Frequenzbereich: identische FFT-Auswertung beider Modelle
figure('Name','DSM - Bitstream-Spektrum');
semilogx(Rref.f(2:end),Rref.dBFS(2:end),'Color',[.4 .4 .4]); hold on;
if runSimulink
    semilogx(Rsim.f(2:end),Rsim.dBFS(2:end),'b');
    legend('DELSIG','Simulink','Location','best');
else
    legend('DELSIG');
end
xline(BW,'r--','1 kHz','HandleVisibility','off');
xline(fx,'g--','Testton','HandleVisibility','off');
grid on; xlabel('Frequenz [Hz]'); ylabel('Leistung [dBFS/bin]');
title(sprintf('%s: SNDR = %.2f dB',mode,Rsim.SNDR));
xlim([fs/N fs/2]); ylim([-190 10]); hold off;

%% 8. Zeitbereich: reale Projektfrequenz, nach Einschwingphase
tr = (0:N-1)'*Ts*1e6;
figure('Name','DSM - Zeitbereich bei Projektfrequenz');
subplot(3,1,1); plot(tr,u(idx),'r'); grid on;
ylabel('u'); xlim([0 2/fx*1e6]);
subplot(3,1,2); plot(tr,y1sim(idx),'g',tr,y2sim(idx),'m'); grid on;
ylabel('Zustaende'); legend('y1','y2'); xlim([400 500]);
subplot(3,1,3); stairs(tr,vsim(idx),'b'); grid on;
ylabel('v'); xlabel('Zeit [us]'); xlim([400 500]); ylim([-1.2 1.2]);

%% 9. Separate 64-Sample-Visualisierung, wie bei erster Ordnung
% Zwei Perioden in 64 Samples erfordern 31.25 kHz statt 488 Hz.
% Nicht zur SNR-Messung oder zur Hardware-Stabilitaetsfreigabe verwenden!
if runVisual
    Nvis = 64; cyclesvis = 2;
    tv = (0:Nvis-1)'*Ts;
    uv = A*sin(2*pi*(cyclesvis*fs/Nvis)*tv + pi/4);
    if runSimulink
        [x1v,x2v,vv] = runModel(simIn,tv,uv);
    else
        [vv,xv] = simulateDSM(uv.',ABCDuse);
        xv = [zeros(2,1), xv(:,1:end-1)];
        x1v = xv(1,:).'; x2v = xv(2,:).'; vv = vv(:);
    end
    figure('Name','DSM - 64 Samples (Demonstration)');
    nv = (0:Nvis-1)';
    plot(nv,uv,'r-x'); hold on;
    plot(nv,x1v,'g',nv,x2v,'m'); stairs(nv,vv,'b');
    grid on; xlabel('t/T'); ylabel('Normierte Amplitude');
    legend('u','y1','y2','v'); xlim([0 Nvis-1]);
    title('2nd Order \Sigma\Delta - 64 Samples, 31.25 kHz'); hold off;
end

%% 10. Parameter fuer Hardware- und spaeteren Filterentwurf sichern
save('DSM_design_parameters.mat','a','g','b','c','ABCD','ABCDs', ...
     'ABCDuse','a1_val','a2_val','b1_val','c1_val','c2_val', ...
     'fs','Ts','BW','OSR','fx','A','umax','xlim_target','mode','Hinf');
% Der Dezimationsfilter des Professors wird separat dimensioniert.
% Seine Filterparameter sind noch keine verifizierte 100-dB-Filterkette.

%% Lokale Funktion: Simulink starten und Ausgaenge verifizieren
function [y1,y2,v] = runModel(simIn,t,u)
    sig.time = t(:);
    sig.signals(1).values = u(:);
    sig.signals(1).dimensions = 1;
    simIn = simIn.setExternalInput(sig);
    simIn = simIn.setModelParameter('StopTime',num2str(t(end),17));
    out = sim(simIn);
    names = {'y1','y2','v'};
    values = cell(1,3);
    tol = max(1e-12,(t(2)-t(1))*1e-5);
    for j = 1:3
        d = out.yout.get(names{j}).Values;
        values{j} = d.Data(:);
        assert(numel(values{j})==numel(t) && numel(d.Time)==numel(t), ...
            ['Sample-Anzahl falsch: ' names{j}]);
        assert(max(abs(d.Time(:)-t(:)))<tol, ...
            ['Zeitvektor falsch: ' names{j}]);
        assert(all(isfinite(values{j})),['Nicht endliche Werte: ' names{j}]);
    end
    y1=values{1}; y2=values{2}; v=values{3};
    assert(all(abs(abs(v)-1)<1e-9),'Komparator muss +1/-1 liefern.');
end

%% Lokale Funktion: identische In-Band-Leistungsmessung
function R = measureDSM(v,fs,BW,cycles)
    v = v(:); N = numel(v); n = (0:N-1)';
    assert(mod(N,2)==0 && all(isfinite(v)) && all(abs(abs(v)-1)<1e-9), ...
           'Ungueltige Bitstream-Daten.');
    % Periodisches Hann-Fenster und energie-korrigierte FFT.
    w = 0.5-0.5*cos(2*pi*n/N);
    V = fft(v.*w);
    P = abs(V(1:N/2+1)).^2/(N*sum(w.^2));
    P(2:end-1)=2*P(2:end-1);
    f = (0:N/2)'*fs/N;
    band = f<=BW;
    sig = false(size(f)); sig(cycles:cycles+2)=true;
    assert(all(band(sig)),'Nutzsignalbins liegen ausserhalb des Signalbandes.');
    % Hann verteilt DC auf Bin 0 und 1; beide fuer SNR/SNDR ausschliessen.
    dc = false(size(f)); dc(1:2)=true;
    residual = band & ~sig;
    noiseDist = residual & ~dc;
    % Nur zweite Harmonische liegt fuer die Projektparameter im Basisband.
    % Gefaltete hochordentliche Harmonische werden nicht separat entfernt.
    noise = noiseDist;
    if 2*cycles*fs/N <= BW
        h2 = 2*cycles+1;
        noise(max(1,h2-1):min(numel(f),h2+1))=false;
    end
    R.Psignal=sum(P(sig));
    R.Pnoise=sum(P(noise));
    R.SNR=10*log10(R.Psignal/max(R.Pnoise,realmin));
    R.SNDR=10*log10(R.Psignal/max(sum(P(noiseDist)),realmin));
    R.SNDRdc=10*log10(R.Psignal/max(sum(P(residual)),realmin));
    R.f=f; R.dBFS=10*log10(max(P/0.5,realmin));
end

%% Lokale Funktion: Ergebnisse ausgeben
function showResult(name,R,target)
    fprintf('\n=== %s ===\n',name);
    fprintf('Signalleistung: %.6e | Rauschleistung: %.6e\n',R.Psignal,R.Pnoise);
    fprintf('SNR: %.2f dB | SNDR: %.2f dB | SNDR inkl. DC: %.2f dB\n', ...
        R.SNR,R.SNDR,R.SNDRdc);
    if R.SNDRdc >= target
        fprintf('Konservatives %.0f-dB-Ziel im idealen Modell erreicht.\n',target);
    else
        fprintf('Konservatives %.0f-dB-Ziel nicht erreicht.\n',target);
    end
end

%% Automatischer Export der Koeffizienten fuer Ngspice

% Projektordner (in Docker unter /foss/designs eingebunden)
exportPath = '\\wsl.localhost\ubuntu\home\julia\Master\1.Semester\DRMSrepo';

% Dateipfad erstellen
filename = fullfile(exportPath, 'DSM_coefficients.inc');

% Datei zum Schreiben oeffnen
fid = fopen(filename, 'w');
assert(fid ~= -1, 'Datei konnte nicht erstellt werden.');

% Koeffizienten im Ngspice-Format speichern
fprintf(fid, '.param a1=%.16g\n', a1_val);
fprintf(fid, '.param a2=%.16g\n', a2_val);
fprintf(fid, '.param b1=%.16g\n', b1_val);
fprintf(fid, '.param c1=%.16g\n', c1_val);
fprintf(fid, '.param c2=%.16g\n', c2_val);

% Datei schliessen
fclose(fid);

fprintf('\nNgspice-Koeffizienten erfolgreich exportiert.\n');

%% 11. Vergleich zwischen Simulink und Ngspice

% Ngspice-Daten aus dem gemeinsamen Docker-Projektordner
filename = fullfile(exportPath, 'DSM_ngspice.txt');

data = readmatrix(filename, ...
    'FileType','text','NumHeaderLines',1);

%% Ngspice-Signale extrahieren
t_spice  = data(:,1);
u_spice  = data(:,2);
y1_spice = data(:,3);
y2_spice = data(:,4);
v_spice  = data(:,5);

%% Gemeinsames Zeitraster erstellen
% Abtastung gegen Ende von phi1 (480 ns nach Taktbeginn)
t_offset = 480e-9;

% Nur den gemeinsam simulierten Zeitbereich verwenden
idx_cmp = (t + t_offset <= t_spice(end));

t_cmp    = t(idx_cmp);
t_sample = t_cmp + t_offset;

% Adaptive Ngspice-Zeitschritte auf MATLAB-Zeitraster bringen
y1_cmp = interp1(t_spice,y1_spice,t_sample);
y2_cmp = interp1(t_spice,y2_spice,t_sample);
v_cmp  = interp1(t_spice,v_spice,t_sample);

%% Gemeinsame Darstellung
figure('Name','Simulink vs Ngspice');

subplot(3,1,1);
stairs(t_cmp*1e6,y1sim(idx_cmp),'b'); hold on;
stairs(t_cmp*1e6,y1_cmp,'r--');
ylabel('y1 [V]');
title('Integrator 1');
legend('Simulink','Ngspice');
grid on;
xlim([400 500]);

subplot(3,1,2);
stairs(t_cmp*1e6,y2sim(idx_cmp),'b'); hold on;
stairs(t_cmp*1e6,y2_cmp,'r--');
ylabel('y2 [V]');
title('Integrator 2');
legend('Simulink','Ngspice');
grid on;
xlim([400 500]);

subplot(3,1,3);
stairs(t_cmp*1e6,vsim(idx_cmp),'b'); hold on;
stairs(t_cmp*1e6,v_cmp,'r--');
ylabel('Bitstream [V]');
xlabel('Time [us]');
title('Comparator Output');
legend('Simulink','Ngspice');
ylim([-1.2 1.2]);
grid on;
xlim([400 500]);

%% Maximale Integrator-Aussteuerungen vergleichen
fprintf('\n=== Simulink vs Ngspice ===\n');
fprintf('                 Simulink     Ngspice\n');
fprintf('Max |y1| [V]:    %.4f       %.4f\n', ...
    max(abs(y1sim(idx_cmp))),max(abs(y1_cmp)));
fprintf('Max |y2| [V]:    %.4f       %.4f\n', ...
    max(abs(y2sim(idx_cmp))),max(abs(y2_cmp)));