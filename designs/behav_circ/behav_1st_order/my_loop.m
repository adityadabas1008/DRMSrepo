input = -0.5;
tank  = 0;
bits  = [];

for n = 1:20
    if tank >= 0, dac = 1; else, dac = -1; end   % 1. look at the tank
    change = input - dac;                        % 2. calculate the change
    tank   = tank + change                       % 3. new tank level
    bits   = [bits dac];                         % write down the DAC value
end

bits
mean(bits)