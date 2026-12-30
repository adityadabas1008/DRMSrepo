v {xschem version=3.4.8RC file_version=1.3}
G {}
K {}
V {}
S {}
F {}
E {}
N 80 -0 120 -0 {lab=EN}
N 300 -0 340 0 {lab=EN_B}
N 40 30 40 100 {lab=A}
N 380 30 380 100 {lab=A}
N 210 100 380 100 {lab=A}
N 210 100 210 130 {lab=A}
N 40 100 210 100 {lab=A}
N 380 -100 380 -30 {lab=B}
N 40 -100 40 -30 {lab=B}
N 210 -100 380 -100 {lab=B}
N 210 -130 210 -100 {lab=B}
N 380 -0 460 0 {lab=VDD}
N -30 -0 40 0 {lab=VSS}
N 40 -100 210 -100 {lab=B}
C {sg13g2_pr/sg13_lv_nmos.sym} 60 0 2 0 {name=M1
l=0.13u
w=2u
ng=1
m=1
mm_ok=1
model=sg13_lv_nmos
spiceprefix=X
}
C {sg13g2_pr/sg13_lv_pmos.sym} 360 0 0 0 {name=M2
l=0.13u
w=4u
ng=1
m=1
mm_ok=1
model=sg13_lv_pmos
spiceprefix=X
}
C {iopin.sym} 210 130 1 0 {name=p1 lab=A}
C {iopin.sym} 210 -130 3 0 {name=p2 lab=B}
C {iopin.sym} 120 0 0 0 {name=p3 lab=EN}
C {iopin.sym} 300 0 2 0 {name=p4 lab=EN_B}
C {iopin.sym} 460 0 0 0 {name=p5 lab=VDD}
C {iopin.sym} -30 0 2 0 {name=p6 lab=VSS}
