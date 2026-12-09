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