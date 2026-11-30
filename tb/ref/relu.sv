// PLACEHOLDER referensi supaya testbench bisa dicoba sebelum RTL Labiib masuk.
// Dipakai hanya jika src/relu.sv belum ada (lihat tb/run_unit.sh). Jangan dikumpulkan sebagai desain.
module relu #(
    parameter int ACC_W = 24
) (
    input  logic signed [ACC_W-1:0] din,
    output logic signed [ACC_W-1:0] dout
);
  always_comb begin
    if (din[ACC_W-1]) dout = '0;
    else dout = din;
  end
endmodule
