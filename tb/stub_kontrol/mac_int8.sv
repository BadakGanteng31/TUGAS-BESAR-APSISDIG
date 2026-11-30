// STUB SEMENTARA - modul milik Labiib (RTL datapath). Ganti dengan versi resmi.
// Dibuat Raenaldi hanya untuk menguji modul kontrol (tb/run_dev.sh). Bukan bagian desain,
// jangan dikumpulkan. Port = USULAN, belum dibekukan; lihat docs/antarmuka_kontrol.md bagian 3.3.
// MAC INT8 serial, akumulator 24 bit.
//   en=1, clr=0 : acc <= acc  + a*b
//   en=1, clr=1 : acc <= init + a*b   (mulai jumlah baru tanpa siklus kosong)
module mac_int8 (
    input  logic               clk,
    input  logic               rst,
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
