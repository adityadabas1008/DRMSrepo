%% Delta-Sigma-Modulator 2. Ordnung
% DELSIG Toolbox und Simulink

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

A = 0.5;
Hinf = 1.5;
nlev = 2;
xlim_target = [0.8 0.8];

compareNgspice = true;


%% 2. NTF-Entwurf und Zustandsskalierung

H = synthesizeNTF(L,OSR,0,Hinf);
[a,g,b,c] = realizeNTF(H,form);

b(2:end) = 0;

ABCD = stuffABCD(a,g,b,c,form);

[ABCDs,umax] = scaleABCD( ...
    ABCD,nlev,fx/fs,xlim_target);

[a,g,b,c] = mapABCD(ABCDs,form);

% Tatsaechliche Kapazitaeten aus Xschem
C1 = 27e-12;
C2 = 4.7e-12;
C3 = 30e-12;
C4 = 6e-12;
C6 = 3.7e-12;

a1_val = C2/C1;
b1_val = C2/C1;
a2_val = C6/C3;
c1_val = C4/C3;
c2_val = c(2);

ABCDs = [1       0       b1_val  -a1_val;
    c1_val  1       0       -a2_val;
    0       c2_val  0        0];

%assert(norm(ABCDmodel-ABCDs,'fro') < 1e-9, ...
%    'ABCD passt nicht zur Simulink-Topologie.');

fprintf('\n=== Entwurf ===\n');
fprintf('OSR = %.0f | fx = %.5f Hz\n',OSR,fx);
fprintf('a1 = %.10g\n',a1_val);
fprintf('a2 = %.10g\n',a2_val);
fprintf('b1 = %.10g\n',b1_val);
fprintf('c1 = %.10g\n',c1_val);
fprintf('c2 = %.10g\n',c2_val);
fprintf('umax = %.4f\n',umax);

%% 3. Eingangssignal und DELSIG-Simulation

t = (0:N-1)'*Ts;
u = A*sin(2*pi*fx*(t+491e-9));

[v_ref,x_ref,~,~] = simulateDSM(u.',ABCDs);
v_ref = v_ref(:);

Rref = measureDSM(v_ref,fs,BW,cycles);

%% 4. Simulink-Simulation

simIn = Simulink.SimulationInput('dsm_l2_sim');

simIn = simIn.setVariable('Ts',Ts);
simIn = simIn.setVariable('a1_val',a1_val);
simIn = simIn.setVariable('a2_val',a2_val);
simIn = simIn.setVariable('b1_val',b1_val);
simIn = simIn.setVariable('c1_val',c1_val);
simIn = simIn.setVariable('c2_val',c2_val);

simIn = simIn.setModelParameter( ...
    'SolverType','Fixed-step', ...
    'Solver','FixedStepDiscrete', ...
    'FixedStep',num2str(Ts,17), ...
    'StartTime','0', ...
    'StopTime',num2str(t(end),17), ...
    'SaveOutput','on', ...
    'OutputSaveName','yout', ...
    'SaveFormat','Dataset');

sig.time = t;
sig.signals.values = u;
sig.signals.dimensions = 1;

simIn = simIn.setExternalInput(sig);

out = sim(simIn);

y1sim = out.yout.get('y1').Values.Data;
y2sim = out.yout.get('y2').Values.Data;
vsim  = out.yout.get('v').Values.Data;

y1sim = y1sim(:);
y2sim = y2sim(:);
vsim  = vsim(:);

assert(numel(vsim)==N,'Falsche Sample-Anzahl.');

Rsim = measureDSM(vsim,fs,BW,cycles);

%% 5. Theoretisches SQNR

AA = ABCDs(1:2,1:2);
Bu = ABCDs(1:2,3);
Bv = ABCDs(1:2,4);
CC = ABCDs(3,1:2);

Acl = AA+Bv*CC;

fb = linspace(0,BW,4097);

ntfb = arrayfun(@(f) ...
    1+CC*((exp(2i*pi*f/fs)*eye(2)-Acl)\Bv),fb);

stfx = CC*((exp(2i*pi*fx/fs)*eye(2)-Acl)\Bu);

Delta = 2;
Pq = (Delta^2/12)*(2/fs)*trapz(fb,abs(ntfb).^2);

SQNRtheory = 10*log10((A^2/2)*abs(stfx)^2/Pq);

%% 6. Ergebnisse

fprintf('\n=== Ergebnisse ===\n');

fprintf('Theoretisches SQNR: %.2f dB\n',SQNRtheory);

fprintf('DELSIG:   SNR = %.2f dB | SNDR = %.2f dB\n', ...
    Rref.SNR,Rref.SNDR);

fprintf('Simulink: SNR = %.2f dB | SNDR = %.2f dB\n', ...
    Rsim.SNR,Rsim.SNDR);

fprintf('Simulink SNDR inkl. DC: %.2f dB\n',Rsim.SNDRdc);

fprintf('Identische Bits: %.2f %%\n',100*mean(vsim==v_ref));

fprintf('Max. |y1|: %.4f V\n',max(abs(y1sim)));
fprintf('Max. |y2|: %.4f V\n',max(abs(y2sim)));

%% 7. Frequenzbereich

figure('Name','DSM Spektrum');

semilogx(Rref.f(2:end),Rref.dBFS(2:end),'k');
hold on;
semilogx(Rsim.f(2:end),Rsim.dBFS(2:end),'b--');

xline(BW,'r--','Bandbreite','HandleVisibility','off');
xline(fx,'g--','Testton','HandleVisibility','off');

legend('DELSIG','Simulink');
xlabel('Frequenz [Hz]');
ylabel('Leistung [dBFS/bin]');

xlim([fs/N fs/2]);
ylim([-190 10]);
grid on;

%% 8. Zeitbereich

figure('Name','DSM Zeitbereich');

subplot(3,1,1);
plot(t*1e6,u,'r');
ylabel('u [V]');
xlim([0 4100]);
grid on;

subplot(3,1,2);
stairs(t*1e6,y1sim,'g'); hold on;
stairs(t*1e6,y2sim,'m');
legend('y1','y2');
ylabel('Spannung [V]');
xlim([400 500]);
grid on;

subplot(3,1,3);
stairs(t*1e6,vsim,'b');
ylabel('v [V]');
xlabel('Zeit [us]');
xlim([400 500]);
ylim([-1.2 1.2]);
grid on;

%% 9. Optionaler Ngspice-Vergleich

if compareNgspice

    filename = '\\wsl.localhost\ubuntu\home\julia\Master\1.Semester\DRMSrepo\DSM_ngspice.txt';

    data = readmatrix(filename,'NumHeaderLines',1);

    % Nur die ersten 4100 Samples verwenden
    M = min(4100,size(data,1));
    data = data(1:M,:);

    assert(size(data,2)==5 && M>100 && ...
        all(isfinite(data(:))),'Ungueltige Ngspice-Daten.');

    t_cmp  = data(:,1)-480e-9;
    u_cmp  = data(:,2);
    y1_cmp = data(:,3);
    y2_cmp = data(:,4);
    v_cmp  = data(:,5);

    assert(max(abs(t_cmp-(0:M-1)'*Ts))<1e-10, ...
        'Ungueltiges Zeitraster.');

    % Referenz direkt aus dem gemessenen Eingangssignal
    assert(max(abs(u_cmp-u(1:M))) < 1e-7, ...
        'Eingangssignale stimmen nicht ueberein.');

    v_cmp_ref = vsim(1:M);
    x_cmp_ref = [y1sim(1:M),y2sim(1:M)].';
    v_spice_bits = 2*(v_cmp>0)-1;
    valid = t_cmp>=100e-6;

    match = 100*mean(v_spice_bits(valid)==v_cmp_ref(valid));

    % Referenz mit endlicher OP-AMP-Verstaerkung
    A0 = 10000;

    r1 = C2/C1;
    r2 = (C4+C6)/C3;

    alpha = (A0+1)./(A0+1+[r1;r2]);
    beta  = A0./(A0+1+[r1;r2]);

    ABCD_nonideal = ABCDs;
    ABCD_nonideal(1:2,:) = diag(beta)*ABCDs(1:2,:);
    ABCD_nonideal(1,1) = alpha(1);
    ABCD_nonideal(2,2) = alpha(2);

    v_nonideal = simulateDSM(u_cmp.',ABCD_nonideal);
    v_nonideal = v_nonideal(:);

    match_nonideal = 100*mean( ...
        v_spice_bits(valid)==v_nonideal(valid));

    fprintf('Bituebereinstimmung nichtideal: %.2f %%\n', ...
        match_nonideal);
    % Integrationsfehler

    % Nichtideale Integrationsfehler

    e1_nonideal = y1_cmp(2:end) ...
        - alpha(1)*y1_cmp(1:end-1) ...
        - beta(1)*(b1_val*u_cmp(1:end-1) ...
        - a1_val*v_cmp(1:end-1));

    e2_nonideal = y2_cmp(2:end) ...
        - alpha(2)*y2_cmp(1:end-1) ...
        - beta(2)*(c1_val*y1_cmp(1:end-1) ...
        - a2_val*v_cmp(1:end-1));

fprintf('RMS-Fehler y1 nichtideal: %.3e V\n',rms(e1_nonideal));
fprintf('RMS-Fehler y2 nichtideal: %.3e V\n',rms(e2_nonideal));
    e1 = diff(y1_cmp) ...
        - b1_val*u_cmp(1:end-1) ...
        + a1_val*v_cmp(1:end-1);

    e2 = diff(y2_cmp) ...
        - c1_val*y1_cmp(1:end-1) ...
        + a2_val*v_cmp(1:end-1);

    fprintf('\n=== Ngspice ===\n');
    fprintf('Samples: %d\n',M);
    fprintf('Identische Bits: %.2f %%\n',match);
    fprintf('Max. |y1|: %.4f V\n',max(abs(y1_cmp)));
    fprintf('Max. |y2|: %.4f V\n',max(abs(y2_cmp)));
    fprintf('RMS-Integrationsfehler y1: %.3e V\n',rms(e1));
    fprintf('RMS-Integrationsfehler y2: %.3e V\n',rms(e2));

    figure('Name','Referenz vs Ngspice');

    refData = [u_cmp,x_cmp_ref.',v_cmp_ref];
    spiceData = [u_cmp,y1_cmp,y2_cmp,v_cmp];
    labels = {'u [V]','y1 [V]','y2 [V]','v [V]'};

    for j = 1:4
        subplot(4,1,j);
        stairs(t_cmp*1e6,refData(:,j),'b');
        hold on;
        stairs(t_cmp*1e6,spiceData(:,j),'r--');
        ylabel(labels{j});
        xlim([400 500]);
        grid on;
    end

    legend('Simulink','Ngspice');
    xlabel('Zeit [us]');

end

%% Untersuchung der endlichen OP-AMP-Verstaerkung

gain_dB = 60:5:100;
SNDR = zeros(size(gain_dB));

for k = 1:numel(gain_dB)

    A0 = 10^(gain_dB(k)/20);

    alpha = (A0+1)/(A0+2);
    beta = A0/(A0+2);

    ABCD_nonideal = ABCDs;

    ABCD_nonideal(1:2,:) = beta*ABCDs(1:2,:);

    ABCD_nonideal(1,1) = alpha;
    ABCD_nonideal(2,2) = alpha;

    v_nonideal = simulateDSM(u.',ABCD_nonideal);

    R = measureDSM(v_nonideal,fs,BW,cycles);
    SNDR(k) = R.SNDR;

end

figure('Name','Einfluss der OP-AMP-Verstaerkung');

plot(gain_dB,SNDR,'o-');
hold on;
yline(100,'r--','Projektziel');
yline(Rref.SNDR,'k--','Ideale Referenz');

xlabel('OP-AMP DC-Gain [dB]');
ylabel('SNDR [dB]');
grid on;

%% Lokale Funktion: SNR und SNDR

function R = measureDSM(v,fs,BW,cycles)

    v = v(:);
    N = numel(v);

    assert(mod(N,2)==0 && ...
        all(abs(abs(v)-1)<1e-9),'Ungueltiger Bitstream.');

    % Periodisches Hann-Fenster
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

    % Zweite Harmonische fuer SNR ausschliessen
    if 2*cycles*fs/N<=BW
        h2 = 2*cycles+1;
        noise(h2-1:h2+1) = false;
    end

    Ps = sum(P(sig));

    R.SNR = 10*log10(Ps/max(sum(P(noise)),realmin));
    R.SNDR = 10*log10(Ps/max(sum(P(noiseDist)),realmin));
    R.SNDRdc = 10*log10(Ps/max(sum(P(residual)),realmin));

    R.f = f;
    R.dBFS = 10*log10(max(P/0.5,realmin));

end