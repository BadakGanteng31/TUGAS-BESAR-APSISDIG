// maxpool2x2 - max-pool 2x2 berjalan (modul Labiib, datapath).
// FSM mengirim 4 nilai satu jendela secara berurutan.
//   rst        : dout <= 0
//   en & clr   : dout <= din            (nilai pertama jendela)
//   en & !clr  : dout <= max(dout, din)
//   en = 0     : dout tertahan
module maxpool2x2 (
    input  logic              clk,
    input  logic              rst,   // sinkron, aktif tinggi
    input  logic              en,
    input  logic              clr,
    input  logic signed [7:0] din,
    output logic signed [7:0] dout
);
    always_ff @(posedge clk) begin
        if (rst)                             dout <= '0;
        else if (en && (clr || din > dout))  dout <= din;
    end
endmodule
