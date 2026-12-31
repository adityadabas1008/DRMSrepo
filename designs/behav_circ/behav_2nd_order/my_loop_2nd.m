clear
fs = 1e6;                 % clock
N  = 2^16;                % number of rounds
f  = 13*fs/N;             % sine: exactly 13 waves, about 198 Hz
u  = 0.5*sin(2*pi*f*(0:N-1)/fs);

tank1 = 0;
tank2 = 0;
bits  = zeros(1,N);
max1 = 0;
max2 = 0;

for n = 1:N
    if tank2 >= 0, dac = 1; else, dac = -1; end   % look at tank 2
    tank2   = tank2 + 0.5*tank1 - 0.2*dac;        % new level of tank 2
    tank1   = tank1 + 0.2*u(n)  - 0.2*dac;        % new level of tank 1
    bits(n) = dac;
    max1 = max(max1, abs(tank1));
    max2 = max(max2, abs(tank2));
end
w     = 0.5 - 0.5*cos(2*pi*(0:N-1)/N);   % window: fade in and out
S     = abs(fft(bits.*w)).^2;            % the spectrum
stone = 13:15;                           % where the sine is
band  = 3:66;                            % everything up to 1 kHz
sand  = setdiff(band, stone);            % the band without the sine
SNR   = 10*log10(sum(S(stone))/sum(S(sand)))
max1
max2