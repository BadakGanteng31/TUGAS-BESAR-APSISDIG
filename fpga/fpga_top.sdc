# Constraint timing wrapper FPGA (DE1-SoC / DESim): clock papan 50 MHz.
# Pin mapping tidak dibuat: keputusan beku tim memakai DESim, bukan board fisik.
create_clock -name CLOCK_50 -period 20.000 [get_ports CLOCK_50]
derive_clock_uncertainty
