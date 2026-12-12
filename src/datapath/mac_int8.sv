// mac_int8 - MAC INT8 serial, akumulator ACC_W bit (modul Labiib, datapath).
// Spek: docs/tubes-context.md bagian 10 v2. Default ACC_W = 24 (keputusan beku bagian 3).
//   rst        : acc <= 0
//   en & clr   : acc <= init + a*b   (mulai jumlah baru tanpa siklus kosong)
//   en & !clr  : acc <= acc  + a*b
//   en = 0     : acc tertahan
// Syarat: ACC_W >= 16 (hasil kali a*b selebar 16 bit). Terukur: conv butuh 14 bit, FC 16 bit.
module mac_int8 #(
    parameter int ACC_W = 24
) (
    input  logic                    clk,
    input  logic                    rst,   // sinkron, aktif tinggi
    input  logic                    en,
    input  logic                    clr,
    input  logic signed [ACC_W-1:0] init,
    input  logic signed [7:0]       a,
    input  logic signed [7:0]       b,
    output logic signed [ACC_W-1:0] acc
);
    logic signed [15:0] prod;
    assign prod = a * b;

    always_ff @(posedge clk) begin
        if (rst)     acc <= '0;
        else if (en) acc <= (clr ? init : acc) + ACC_W'(prod);   // sign-extend ke ACC_W bit
    end
endmodule
