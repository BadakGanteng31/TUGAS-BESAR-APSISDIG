// mac_int8 - MAC INT8 serial, akumulator 24 bit (modul Labiib, datapath).
// Spek: docs/tubes-context.md bagian 10 v2.
//   rst        : acc <= 0
//   en & clr   : acc <= init + a*b   (mulai jumlah baru tanpa siklus kosong)
//   en & !clr  : acc <= acc  + a*b
//   en = 0     : acc tertahan
module mac_int8 (
    input  logic               clk,
    input  logic               rst,   // sinkron, aktif tinggi
    input  logic               en,
    input  logic               clr,
    input  logic signed [23:0] init,
    input  logic signed [7:0]  a,
    input  logic signed [7:0]  b,
    output logic signed [23:0] acc
);
    logic signed [15:0] prod;
    assign prod = a * b;

    always_ff @(posedge clk) begin
        if (rst)     acc <= '0;
        else if (en) acc <= (clr ? init : acc) + {{8{prod[15]}}, prod};
    end
endmodule
