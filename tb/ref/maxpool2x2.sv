// PLACEHOLDER referensi supaya testbench bisa dicoba sebelum RTL Labiib masuk.
// Dipakai hanya jika src/maxpool2x2.sv belum ada (lihat tb/run_unit.sh).
module maxpool2x2 #(
    parameter int ACC_W = 24
) (
    input  logic signed [ACC_W-1:0] a,
    input  logic signed [ACC_W-1:0] b,
    input  logic signed [ACC_W-1:0] c,
    input  logic signed [ACC_W-1:0] d,
    output logic signed [ACC_W-1:0] y
);
  logic signed [ACC_W-1:0] m_ab, m_cd;
  always_comb begin
    m_ab = (a > b) ? a : b;
    m_cd = (c > d) ? c : d;
    y    = (m_ab > m_cd) ? m_ab : m_cd;
  end
endmodule
