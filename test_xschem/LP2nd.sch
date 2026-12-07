v {xschem version=3.4.8RC file_version=1.3}
G {}
K {}
V {}
S {}
F {}
E {}
B 0 -140 -90 -130 -60 {}
B 0 -160 -110 -150 -60 {}
B 0 470 -90 480 -60 {}
B 0 450 -110 460 -60 {}
B 0 470 -270 590 -250 {}
N -250 -180 -200 -180 {lab=#net1}
N -200 -180 -200 -160 {lab=#net1}
N -80 -180 -60 -180 {lab=#net2}
N -200 -180 -160 -180 {lab=#net1}
N 30 -180 60 -180 {lab=#net3}
N -80 -180 -80 -160 {lab=#net2}
N -100 -180 -80 -180 {lab=#net2}
N -80 -100 -80 -60 {lab=0}
N 40 -120 60 -120 {lab=0}
N 40 -120 40 -60 {lab=0}
N 240 -180 300 -180 {lab=y1}
N 150 -250 240 -250 {lab=y1}
N 240 -180 240 -150 {lab=y1}
N 180 -150 240 -150 {lab=y1}
N 30 -250 90 -250 {lab=#net3}
N 30 -250 30 -180 {lab=#net3}
N 0 -180 30 -180 {lab=#net3}
N 240 -250 240 -180 {lab=y1}
N 410 170 410 200 {lab=0}
N 130 170 130 200 {lab=0}
N 130 80 130 110 {lab=phi1}
N 410 80 410 110 {lab=phi2}
N -150 -130 -150 -110 {lab=phi2}
N -160 -150 -130 -150 {lab=0}
N -130 -150 -130 -60 {lab=0}
N -160 -130 -150 -130 {lab=phi2}
N -300 -240 -300 -220 {lab=0}
N -320 -240 -300 -240 {lab=0}
N -320 -240 -320 -220 {lab=0}
N -30 -260 -30 -220 {lab=phi2}
N -50 -240 -50 -220 {lab=0}
N -70 -240 -50 -240 {lab=0}
N -70 -240 -70 -220 {lab=0}
N -280 -260 -280 -220 {lab=phi1}
N -320 -260 -280 -260 {lab=phi1}
N -70 -260 -30 -260 {lab=phi2}
N -40 -130 -30 -130 {lab=phi1}
N -10 -150 -10 -60 {lab=0}
N -40 -150 -10 -150 {lab=0}
N 360 -180 410 -180 {lab=#net4}
N 410 -180 410 -160 {lab=#net4}
N 530 -180 550 -180 {lab=#net5}
N 410 -180 450 -180 {lab=#net4}
N 640 -180 670 -180 {lab=#net6}
N 530 -180 530 -160 {lab=#net5}
N 510 -180 530 -180 {lab=#net5}
N 530 -100 530 -60 {lab=0}
N 650 -120 670 -120 {lab=0}
N 650 -120 650 -60 {lab=0}
N 850 -180 910 -180 {lab=y2}
N 760 -250 850 -250 {lab=y2}
N 850 -180 850 -150 {lab=y2}
N 790 -150 850 -150 {lab=y2}
N 640 -250 700 -250 {lab=#net6}
N 640 -250 640 -180 {lab=#net6}
N 610 -180 640 -180 {lab=#net6}
N 850 -250 850 -180 {lab=y2}
N 460 -130 460 -110 {lab=phi2}
N 450 -150 480 -150 {lab=0}
N 480 -150 480 -60 {lab=0}
N 450 -130 460 -130 {lab=phi2}
N 310 -240 310 -220 {lab=0}
N 290 -240 310 -240 {lab=0}
N 290 -240 290 -220 {lab=0}
N 580 -260 580 -220 {lab=phi2}
N 560 -240 560 -220 {lab=0}
N 540 -240 560 -240 {lab=0}
N 540 -240 540 -220 {lab=0}
N 330 -260 330 -220 {lab=phi1}
N 290 -260 330 -260 {lab=phi1}
N 540 -260 580 -260 {lab=phi2}
N 570 -130 580 -130 {lab=phi1}
N 580 -130 580 -110 {lab=phi1}
N 600 -150 600 -60 {lab=0}
N 570 -150 600 -150 {lab=0}
N -440 -180 -440 -130 {lab=vin}
N -440 -180 -310 -180 {lab=vin}
N -440 -100 -440 -60 {lab=0}
N -30 -130 -30 -100 {lab=phi1}
N -200 -100 -200 -60 {lab=0}
N 410 -100 410 -60 {lab=0}
C {switch_ngspice.sym} -280 -180 1 0 {name=S1 model=SW1
device_model=".MODEL SW1 SW 
+ VT=0.9 VH=0.01
+ RON=0.01 ROFF=10G "}
C {capa.sym} 120 -250 3 0 {name=C1
m=1
value=1p
footprint=1206
device="ceramic capacitor"}
C {vsource.sym} 130 140 0 0 {name=VCLK1 value="PULSE(0 1.8 10n 1n 1n 480n 1u)"}
C {comp_ngspice.sym} 120 -150 2 1 {name=x1 OFFSET=0 AMPLITUDE=5 GAIN=100000 ROUT=10 COUT=1p}
C {gnd.sym} -80 -60 0 0 {name=l1 lab=0}
C {switch_ngspice.sym} -200 -130 2 0 {name=S2 model=SW1
device_model=".MODEL SW1 SW 
+ VT=0.9 VH=0.01
+ RON=0.01 ROFF=10G "}
C {switch_ngspice.sym} -80 -130 2 0 {name=S3 model=SW1
device_model=".MODEL SW1 SW 
+ VT=0.9 VH=0.01
+ RON=0.01 ROFF=10G "}
C {switch_ngspice.sym} -30 -180 1 0 {name=S4 model=SW1
device_model=".MODEL SW1 SW 
+ VT=0.9 VH=0.01
+ RON=0.01 ROFF=10G "}
C {capa.sym} -130 -180 3 0 {name=C2
m=1
value=1p
footprint=1206
device="ceramic capacitor"}
C {gnd.sym} 40 -60 0 0 {name=l2 lab=0}
C {vsource.sym} 410 140 0 0 {name=VCLK2 value="PULSE(0 1.8 510n 1n 1n 480n 1u)"}
C {gnd.sym} 130 200 0 0 {name=l5 lab=0}
C {gnd.sym} 410 200 0 0 {name=l6 lab=0}
C {gnd.sym} -130 -60 0 0 {name=l7 lab=0}
C {gnd.sym} -320 -220 0 0 {name=l8 lab=0}
C {gnd.sym} -70 -220 0 0 {name=l9 lab=0}
C {gnd.sym} -10 -60 0 0 {name=l10 lab=0}
C {switch_ngspice.sym} 330 -180 1 0 {name=S5 model=SW1
device_model=".MODEL SW1 SW 
+ VT=0.9 VH=0.01
+ RON=0.01 ROFF=10G "}
C {capa.sym} 730 -250 3 0 {name=C3
m=1
value=1p
footprint=1206
device="ceramic capacitor"}
C {comp_ngspice.sym} 730 -150 2 1 {name=x2 OFFSET=0 AMPLITUDE=5 GAIN=100000 ROUT=10 COUT=1p}
C {gnd.sym} 530 -60 0 0 {name=l3 lab=0}
C {switch_ngspice.sym} 410 -130 2 0 {name=S6 model=SW1
device_model=".MODEL SW1 SW 
+ VT=0.9 VH=0.01
+ RON=0.01 ROFF=10G "}
C {switch_ngspice.sym} 530 -130 2 0 {name=S7 model=SW1
device_model=".MODEL SW1 SW 
+ VT=0.9 VH=0.01
+ RON=0.01 ROFF=10G "}
C {switch_ngspice.sym} 580 -180 1 0 {name=S8 model=SW1
device_model=".MODEL SW1 SW 
+ VT=0.9 VH=0.01
+ RON=0.01 ROFF=10G "}
C {capa.sym} 480 -180 3 0 {name=C4
m=1
value=1p
footprint=1206
device="ceramic capacitor"}
C {gnd.sym} 650 -60 0 0 {name=l4 lab=0}
C {gnd.sym} 480 -60 0 0 {name=l11 lab=0}
C {gnd.sym} 290 -220 0 0 {name=l12 lab=0}
C {gnd.sym} 540 -220 0 0 {name=l13 lab=0}
C {gnd.sym} 600 -60 0 0 {name=l14 lab=0}
C {vsource.sym} -440 -130 0 0 {name=VIN value=0.01}
C {gnd.sym} -440 -60 0 0 {name=l15 lab=0}
C {code_shown.sym} -560 -360 0 0 {name=SIMULATION
only_toplevel=true
value="
.tran 10n 20u 0 1n
.save all
"}
C {lab_pin.sym} -440 -180 0 0 {name=p1 sig_type=std_logic lab=vin}
C {lab_pin.sym} 270 -180 1 0 {name=p2 sig_type=std_logic lab=y1}
C {lab_pin.sym} 880 -180 1 0 {name=p3 sig_type=std_logic lab=y2}
C {lab_pin.sym} 410 80 0 0 {name=p4 sig_type=std_logic lab=phi2}
C {lab_pin.sym} 130 80 0 0 {name=p5 sig_type=std_logic lab=phi1}
C {lab_pin.sym} 540 -260 0 0 {name=p6 sig_type=std_logic lab=phi2}
C {lab_pin.sym} 460 -110 3 0 {name=p7 sig_type=std_logic lab=phi2}
C {lab_pin.sym} -70 -260 0 0 {name=p9 sig_type=std_logic lab=phi2}
C {lab_pin.sym} -150 -110 3 0 {name=p8 sig_type=std_logic lab=phi2}
C {lab_pin.sym} -320 -260 0 0 {name=p10 sig_type=std_logic lab=phi1}
C {lab_pin.sym} -30 -100 3 0 {name=p11 sig_type=std_logic lab=phi1}
C {lab_pin.sym} 290 -260 0 0 {name=p12 sig_type=std_logic lab=phi1}
C {lab_pin.sym} 580 -110 3 0 {name=p13 sig_type=std_logic lab=phi1}
C {gnd.sym} -200 -60 0 0 {name=l16 lab=0}
C {gnd.sym} 410 -60 0 0 {name=l17 lab=0}
