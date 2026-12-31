clear
fs = 1e6;                 % clock
N  = 2^16;                % number of rounds
f  = 13*fs/N;             % sine: exactly 13 waves, about 198 Hz
u  = 0.5*sin(2*pi*f*(0:N-1)/fs);

tank = 0;
bits = zeros(1,N);
for n = 1:N
    if tank >= 0, dac = 1; else, dac = -1; end   % 1. look at the tank
    tank    = tank + u(n) - dac;                 % 2. and 3. new tank level
    bits(n) = dac;
end

w     = 0.5 - 0.5*cos(2*pi*(0:N-1)/N);   % window: fade in and out
S     = abs(fft(bits.*w)).^2;            % the spectrum
stone = 13:15;                           % where the sine is
band  = 3:66;                            % everything up to 1 kHz
sand  = setdiff(band, stone);            % the band without the sine
SNR   = 10*log10(sum(S(stone))/sum(S(sand)))