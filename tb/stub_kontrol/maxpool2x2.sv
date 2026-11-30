// STUB SEMENTARA - modul milik Labiib (RTL datapath). Ganti dengan versi resmi.
// Dibuat Raenaldi hanya untuk menguji modul kontrol (tb/run_dev.sh). Bukan bagian desain,
// jangan dikumpulkan. Port = USULAN, belum dibekukan; lihat docs/antarmuka_kontrol.md bagian 3.3.
// Max-pool 2x2 berjalan: FSM mengirim 4 nilai satu jendela berurutan.
//   en=1, clr=1 : dout <= din (nilai pertama jendela)
//   en=1, clr=0 : dout <= max(dout, din)
module maxpool2x2 (
    input  logic              clk,
    input  logic              rst,
    input  logic              en,
    input  logic              clr,
    input  logic signed [7:0] din,
    output logic signed [7:0] dout
);
    always_ff @(posedge clk) begin
        if (rst)                         dout <= '0;
        else if (en && (clr || din > dout)) dout <= din;
    end
endmodule
