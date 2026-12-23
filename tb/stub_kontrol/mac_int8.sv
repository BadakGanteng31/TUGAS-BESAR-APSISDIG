// STUB SEMENTARA - modul milik Labiib (RTL datapath). Ganti dengan versi resmi.
// Dibuat Raenaldi hanya untuk menguji modul kontrol (tb/run_dev.sh). Bukan bagian desain,
// jangan dikumpulkan. Port = USULAN, belum dibekukan; lihat docs/antarmuka_kontrol.md bagian 3.3.
// MAC INT8 serial, akumulator ACC_W bit.
//   en=1, clr=0 : acc <= acc  + a*b
//   en=1, clr=1 : acc <= init + a*b   (mulai jumlah baru tanpa siklus kosong)
module mac_int8 #(
    parameter int ACC_W = 24
) (
    input  logic               clk,
    input  logic               rst,
    input  logic               en,
    input  logic               clr,
    input  logic signed [ACC_W-1:0] init,
    input  logic signed [7:0]  a,
    input  logic signed [7:0]  b,
    output logic signed [ACC_W-1:0] acc
);
    logic signed [15:0] prod;
    assign prod = a * b;

    always_ff @(posedge clk) begin
        if (rst)     acc <= '0;
        else if (en) acc <= (clr ? init : acc) + ACC_W'(prod);
    end
endmodule
