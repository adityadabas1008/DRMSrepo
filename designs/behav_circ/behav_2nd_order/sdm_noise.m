clear
fs = 1e6;                             % clock
N  = 2^16;                            % length of the measurement
f  = 13*fs/N;                         % sine, about 198 Hz
u  = 0.5*sin(2*pi*f*(0:2*N-1)/fs);    % run twice as long

% modulator
tank1 = 0;
tank2 = 0;
C     = 4.7e-12;                             % first capacitor
noise = sqrt(2*1.38e-23*300/C) / 0.75;       % size of the random error
bits  = zeros(1,2*N);
for n = 1:2*N
    if tank2 >= 0, dac = 1; else, dac = -1; end
    tank2   = tank2 + 0.1632*tank1 - 0.1226*dac;
    tank1   = tank1 + 0.2099*(u(n) + noise*randn) - 0.2099*dac;
    bits(n) = dac;
end

% decimator
h1  = ones(1,64)/64;
h3  = conv(h1, conv(h1, h1));
y   = conv(bits, h3);                    y = y(1:64:end);   % SINC3
y   = conv(y, firhalfband(26, 0.25));    y = y(1:2:end);    % HBF1
y   = conv(y, firhalfband(50, 0.25));    y = y(1:2:end);    % HBF2
out = y(101:356);                     % 256 clean values from the middle

% measurement, the same as before
M     = 256;
w     = 0.5 - 0.5*cos(2*pi*(0:M-1)/M);
S     = abs(fft(out.*w)).^2;
stone = 13:15;                        % the sine
band  = 3:66;                         % everything up to 1 kHz
sand  = setdiff(band, stone);
SNR   = 10*log10(sum(S(stone))/sum(S(sand)))