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
    tank2   = tank2 + 0.1632*tank1 - 0.1226*dac;
    tank1   = tank1 + 0.2099*u(n)  - 0.2099*dac;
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

blocks = reshape(bits, 64, []);   % cut the bits into groups of 64
out    = mean(blocks);            % one average per group

figure
plot(out, '.-')

h1   = ones(1,64)/64;               % simple average over 64 bits
h3   = conv(h1, conv(h1, h1));      % the same average, three times
out3 = conv(bits, h3);              % filter the bits
out3 = out3(1:64:end);              % keep every 64th value

hold on
plot(out3, '.-')
xlim([10 30])                       % zoom in on the first top

hb1  = firhalfband(26, 0.25);       % half-band filter 1
out4 = conv(out3, hb1);             % filter
out4 = out4(1:2:end);               % keep every 2nd value

hb2  = firhalfband(50, 0.25);       % half-band filter 2
out5 = conv(out4, hb2);             % filter
out5 = out5(1:2:end);               % keep every 2nd value

figure
plot(out5, '.-')